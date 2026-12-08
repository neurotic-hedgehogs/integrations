defmodule NhRecorder do
  @moduledoc """
  Proof-of-concept Elixir recorder: captures request/response pairs from ExUnit
  tests and distils them into the engine's language-neutral `hg.scape/v1` artefact —
  the SAME JSON the Python engine already evolves. No Python engine change.

  In a real Phoenix integration this wraps `%Plug.Conn{}` after `Phoenix.ConnTest`
  dispatch; here a conn is a plain map with the same fields, so the port is a
  field-mapping. The hard part — which this reproduces faithfully — is the keying:
  `transition_key`, `value_key` and path templatisation must match the engine's
  `scape.py` exactly or lookups silently miss.
  """
  use Agent
  import Bitwise

  # resp headers the engine keeps (scape.py _RESP_HEADERS)
  @keep_headers ~w(content-type set-cookie access-control-allow-origin access-control-allow-credentials)
  @id_pattern ~r/"(?:\w+_?id|id)"\s*:\s*"?([A-Za-z0-9_-]{4,})"?/

  def start_link(persona_names \\ []) do
    Agent.start_link(fn -> %{records: [], pnames: persona_names} end, name: __MODULE__)
  end

  @doc "Record one dispatched conn (a real %Plug.Conn{} or a plain map mirroring its fields)."
  def capture(conn) do
    rec = %{
      method: String.upcase(conn.method),
      path: conn.request_path,
      query: Map.get(conn, :query_string, "") || "",
      req_headers: to_header_map(Map.get(conn, :req_headers, %{})),
      body: Map.get(conn, :body_params, %{}) || %{},
      status: conn.status,
      resp_headers: to_header_map(Map.get(conn, :resp_headers, %{})),
      resp_body: conn.resp_body || ""
    }

    Agent.update(__MODULE__, fn st -> %{st | records: st.records ++ [rec]} end)
    conn
  end

  # A real %Plug.Conn{} gives headers as a LIST of {name, value} tuples, not a map — indexing it
  # with Map.get would crash. Normalize both shapes to a lowercase-keyed map. (Multiple set-cookie
  # headers collapse to the last here; sufficient for persona fingerprinting + the kept scape headers.)
  defp to_header_map(h) when is_map(h), do: h
  defp to_header_map(h) when is_list(h),
    do: Enum.into(h, %{}, fn {k, v} -> {String.downcase(to_string(k)), v} end)
  defp to_header_map(_), do: %{}

  @doc "Distil all captured records into hg.scape/v1 and write it as JSON."
  # out_path defaults to $NH_SCAPE_OUT (the convention the Action sets) then "scape.json",
  # so `NH_SCAPE_RECORD=1 NH_SCAPE_OUT=... mix test` orchestrates it like the Python recorder.
  def finalize(out_path \\ nil) do
    out_path = out_path || System.get_env("NH_SCAPE_OUT") || "scape.json"
    st = Agent.get(__MODULE__, & &1)
    acc = %{pmap: %{}, pnames: st.pnames, personas: MapSet.new(), transitions: %{},
            harvested: [], methods: %{}, params: %{}}

    acc = Enum.reduce(st.records, acc, &distil_record/2)

    templates = Map.keys(acc.methods)

    endpoints =
      Enum.map(templates, fn tmpl ->
        %{
          "path" => String.replace(tmpl, "{id}", "1"),
          "template" => tmpl,
          "methods" => acc.methods[tmpl] |> MapSet.to_list() |> Enum.sort(),
          "params" => Map.get(acc.params, tmpl, MapSet.new()) |> MapSet.to_list() |> Enum.sort(),
          "id_param" => if(String.contains?(tmpl, "{id}"), do: "id", else: :null)
        }
      end)

    spec = %{
      "openapi" => "3.0.0",
      "info" => %{"title" => "recorded (elixir)", "version" => "0"},
      "paths" => build_paths(acc, templates)
    }

    scape = %{
      "version" => "hg.scape/v1",
      "built_with_writes" => true,
      "recorded" => true,
      "spec" => spec,
      "endpoints" => endpoints,
      "values" => [],
      "personas" => MapSet.to_list(acc.personas),
      "harvested_ids" => Enum.uniq(acc.harvested),
      "transitions" => acc.transitions
    }

    File.write!(out_path, :json.encode(scape) |> IO.iodata_to_binary())
    scape
  end

  # --- per-record distillation -------------------------------------------------------

  defp distil_record(rec, acc) do
    {persona, pmap} = persona_for(rec.req_headers, acc.pmap, acc.pnames)
    params = if rec.query == "", do: nil, else: URI.decode_query(rec.query)
    # value_key must use the FIRST query param in query ORDER (Python does next(iter(params.values()))
    # over an insertion-ordered dict). URI.decode_query returns an UNORDERED map, so take the first
    # value from the raw query string instead to keep the key deterministic across runs.
    first_param = if rec.query == "", do: nil, else: ordered_first_query_value(rec.query)
    body = if map_size(rec.body) == 0, do: nil, else: rec.body
    tmpl = templatize(rec.path)
    id_param = if String.contains?(tmpl, "{id}"), do: "id", else: nil
    vkey = value_key(id_param, rec.path, first_param, body)
    key = transition_key(tmpl, rec.method, vkey, persona)

    transitions =
      Map.put_new(acc.transitions, key, %{
        "status" => rec.status,
        "body" => String.slice(rec.resp_body, 0, 2000),
        "headers" => filter_headers(rec.resp_headers),
        "elapsed_ms" => 5.0
      })

    harvested = acc.harvested ++ harvest(rec)
    methods = Map.update(acc.methods, tmpl, MapSet.new([rec.method]), &MapSet.put(&1, rec.method))

    pnames = acc.params
    param_names = if params, do: Map.keys(params), else: []
    params_acc =
      Enum.reduce(param_names, pnames, fn p, m ->
        Map.update(m, tmpl, MapSet.new([p]), &MapSet.put(&1, p))
      end)

    %{acc |
      pmap: pmap,
      personas: MapSet.put(acc.personas, persona),
      transitions: transitions,
      harvested: harvested,
      methods: methods,
      params: params_acc}
  end

  # attribute by auth fingerprint, first distinct creds → persona[0], then [1]… (scape.py parity)
  defp persona_for(headers, pmap, pnames) do
    fp = Map.get(headers, "authorization") || Map.get(headers, "cookie") || ""

    cond do
      fp == "" -> {"anon", pmap}
      Map.has_key?(pmap, fp) -> {pmap[fp], pmap}
      true ->
        idx = map_size(pmap)
        name = Enum.at(pnames, idx) || "user#{idx + 1}"
        {name, Map.put(pmap, fp, name)}
    end
  end

  # numeric or 6+ hex path segments → {id} (mirrors the engine's id detection)
  defp templatize(path) do
    path
    |> String.split("/")
    |> Enum.map(fn
      "" -> ""
      s -> if id_segment?(s), do: "{id}", else: s
    end)
    |> Enum.join("/")
  end

  defp id_segment?(s), do: Regex.match?(~r/^-?\d+$/, s) or Regex.match?(~r/^[0-9a-fA-F]{6,}$/, s)

  # scape.py value_key (first_param = first query value in query order, already decoded)
  defp value_key(id_param, path, first_param, body) do
    tail = path |> String.split("/") |> List.last()

    cond do
      id_param != nil and tail not in [nil, ""] ->
        case Integer.parse(tail) do
          {n, ""} -> n
          _ -> tail
        end

      first_param != nil -> first_param
      body != nil and map_size(body) > 0 -> body
      true -> 0
    end
  end

  # first query param value, in query order, www-form-decoded (matches httpx-parsed params)
  defp ordered_first_query_value(query) do
    case query |> String.split("&", parts: 2) |> List.first() |> String.split("=", parts: 2) do
      [_k, v] -> URI.decode_www_form(v)
      _ -> ""
    end
  end

  # scape.py transition_key: "{tmpl}|{METHOD}|{json(vkey)}|{persona}"
  defp transition_key(tmpl, method, vkey, persona) do
    "#{tmpl}|#{String.upcase(method)}|#{encode_vkey(vkey)}|#{persona}"
  end

  # match Python json.dumps(vkey, sort_keys=True) for the cases that occur
  defp encode_vkey(nil), do: "null"
  defp encode_vkey(true), do: "true"
  defp encode_vkey(false), do: "false"
  defp encode_vkey(v) when is_integer(v), do: Integer.to_string(v)
  defp encode_vkey(v) when is_binary(v), do: json_string(v)
  defp encode_vkey(v) when is_list(v), do: "[" <> Enum.map_join(v, ", ", &encode_vkey/1) <> "]"

  defp encode_vkey(v) when is_map(v) do
    inner =
      v
      |> Enum.sort_by(fn {k, _} -> to_string(k) end)
      # recurse on the VALUE (not :json.encode) so a nested map/list renders with Python's
      # ", "/": " spacing instead of compact JSON — else a nested body mismatches the key.
      |> Enum.map(fn {k, val} -> "#{json_string(to_string(k))}: #{encode_vkey(val)}" end)
      |> Enum.join(", ")

    "{#{inner}}"
  end

  defp encode_vkey(v), do: :json.encode(v) |> IO.iodata_to_binary()

  # JSON string with Python's ensure_ascii=True parity: :json.encode handles the ASCII escaping
  # (quotes, backslashes, control chars) but emits raw UTF-8 for codepoints >= 0x80. Post-process
  # those to \uXXXX (surrogate pair above the BMP) so a unicode body/param value byte-matches
  # scape.py's json.dumps key — otherwise the transition lookup silently misses.
  defp json_string(s) do
    s
    |> :json.encode()
    |> IO.iodata_to_binary()
    |> String.to_charlist()
    |> Enum.map(&escape_codepoint/1)
    |> IO.iodata_to_binary()
  end

  defp escape_codepoint(c) when c < 0x80, do: <<c>>
  defp escape_codepoint(c) when c <= 0xFFFF,
    do: :io_lib.format("\\u~4.16.0b", [c]) |> IO.iodata_to_binary()

  defp escape_codepoint(c) do
    c2 = c - 0x10000
    :io_lib.format("\\u~4.16.0b\\u~4.16.0b", [0xD800 + (c2 >>> 10), 0xDC00 + (c2 &&& 0x3FF)])
    |> IO.iodata_to_binary()
  end

  defp filter_headers(headers) do
    headers |> Enum.filter(fn {k, _} -> k in @keep_headers end) |> Map.new()
  end

  defp harvest(rec) do
    from_body =
      if rec.status && rec.status < 400 do
        Regex.scan(@id_pattern, rec.resp_body) |> Enum.map(&List.last/1)
      else
        []
      end

    tail = rec.path |> String.split("/") |> List.last()
    from_tail = if tail && id_segment?(tail), do: [tail], else: []
    Enum.filter(from_body ++ from_tail, &(&1 && &1 != ""))
  end

  defp build_paths(acc, templates) do
    Map.new(templates, fn tmpl ->
      ops =
        Map.new(acc.methods[tmpl], fn m ->
          params =
            Map.get(acc.params, tmpl, MapSet.new())
            |> MapSet.to_list()
            |> Enum.map(&%{"name" => &1, "in" => "query"})

          {String.downcase(m), %{"responses" => %{"200" => %{"description" => "ok"}}, "parameters" => params}}
        end)

      {tmpl, ops}
    end)
  end
end
