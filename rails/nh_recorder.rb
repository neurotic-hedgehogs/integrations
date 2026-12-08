# frozen_string_literal: true
#
# Ruby recorder: captures request/response pairs from Rails/Rack request specs and
# distils them into the engine's language-neutral `hg.scape/v1` artefact — the SAME
# JSON the Python engine already evolves. No Python engine change.
#
# In a real Rails integration this wraps `Rack::Test` / ActionDispatch::IntegrationTest
# after each request (one `after` hook in rails_helper / a shared example). Here the
# fixture drives Rack::Test directly. The hard part — which this reproduces faithfully —
# is the keying: `transition_key`, `value_key` and path templatisation must match the
# engine's `scape.py` exactly or lookups silently miss.
require "json"

module NhRecorder
  # resp headers the engine keeps (scape.py _RESP_HEADERS)
  KEEP_HEADERS = %w[content-type set-cookie access-control-allow-origin access-control-allow-credentials].freeze
  ID_PATTERN = /"(?:\w+_?id|id)"\s*:\s*"?([A-Za-z0-9_-]{4,})"?/.freeze

  class << self
    def start(persona_names = [])
      @records = []
      @pnames = persona_names
      self
    end

    # Record one request/response. `last_response`/`last_request` are Rack::Test's.
    def capture(method:, path:, query: "", req_headers: {}, body: {}, status:, resp_headers: {}, resp_body: "")
      (@records ||= []) << {
        method: method.to_s.upcase, path: path, query: query || "",
        req_headers: req_headers || {}, body: body || {},
        status: status, resp_headers: resp_headers || {}, resp_body: resp_body || ""
      }
    end

    # Convenience: fold a Rack::Test session's last_request/last_response into a record.
    def capture_rack(session)
      req = session.last_request
      resp = session.last_response
      capture(
        method: req.request_method, path: req.path, query: req.query_string,
        req_headers: { "cookie" => req.env["HTTP_COOKIE"], "authorization" => req.env["HTTP_AUTHORIZATION"] }.compact,
        body: parse_body(req),
        status: resp.status,
        resp_headers: resp.headers.transform_keys { |k| k.to_s.downcase },
        resp_body: resp.body
      )
    end

    def finalize(out_path = nil)
      out_path ||= ENV["NH_SCAPE_OUT"] || "scape.json"
      pmap = {}
      personas = []
      transitions = {}
      harvested = []
      methods = Hash.new { |h, k| h[k] = [] }
      params_by_tmpl = Hash.new { |h, k| h[k] = [] }

      (@records || []).each do |rec|
        persona, pmap = persona_for(rec[:req_headers], pmap)
        personas << persona unless personas.include?(persona)
        params = rec[:query].to_s.empty? ? nil : parse_query(rec[:query])
        body = rec[:body].nil? || rec[:body].empty? ? nil : rec[:body]
        tmpl = templatize(rec[:path])
        id_param = tmpl.include?("{id}") ? "id" : nil
        vkey = value_key(id_param, rec[:path], params, body)
        key = transition_key(tmpl, rec[:method], vkey, persona)
        transitions[key] ||= {
          "status" => rec[:status],
          "body" => rec[:resp_body].to_s[0, 2000],
          "headers" => filter_headers(rec[:resp_headers]),
          "elapsed_ms" => 5.0
        }
        harvested.concat(harvest(rec))
        methods[tmpl] |= [rec[:method]]
        (params&.keys || []).each { |p| params_by_tmpl[tmpl] |= [p] }
      end

      templates = methods.keys
      endpoints = templates.map do |tmpl|
        {
          "path" => tmpl.gsub("{id}", "1"),
          "template" => tmpl,
          "methods" => methods[tmpl].sort,
          "params" => params_by_tmpl[tmpl].sort,
          "id_param" => tmpl.include?("{id}") ? "id" : nil
        }
      end

      scape = {
        "version" => "hg.scape/v1",
        "built_with_writes" => true,
        "recorded" => true,
        "spec" => { "openapi" => "3.0.0", "info" => { "title" => "recorded (ruby)", "version" => "0" },
                    "paths" => build_paths(methods, params_by_tmpl, templates) },
        "endpoints" => endpoints,
        "values" => [],
        "personas" => personas,
        "harvested_ids" => harvested.uniq,
        "transitions" => transitions
      }
      File.write(out_path, JSON.generate(scape))
      scape
    end

    private

    def parse_body(req)
      raw = req.body.read
      req.body.rewind
      return {} if raw.to_s.empty?
      JSON.parse(raw)
    rescue StandardError
      req.params rescue {}
    end

    def parse_query(qs)
      qs.split("&").each_with_object({}) do |pair, h|
        k, v = pair.split("=", 2)
        h[k] = v.to_s
      end
    end

    # attribute by auth fingerprint, first distinct creds -> persona[0], then [1]... (scape.py parity)
    def persona_for(headers, pmap)
      fp = headers["authorization"] || headers["cookie"] || ""
      return ["anon", pmap] if fp.empty?
      return [pmap[fp], pmap] if pmap.key?(fp)
      idx = pmap.size
      name = (@pnames || [])[idx] || "user#{idx + 1}"
      pmap = pmap.merge(fp => name)
      [name, pmap]
    end

    def templatize(path)
      path.split("/").map { |s| s.empty? ? "" : (id_segment?(s) ? "{id}" : s) }.join("/")
    end

    def id_segment?(s)
      s.match?(/^-?\d+$/) || s.match?(/^[0-9a-fA-F]{6,}$/)
    end

    def value_key(id_param, path, params, body)
      tail = path.split("/").last
      if id_param && tail && !tail.empty?
        return tail.match?(/^-?\d+$/) ? tail.to_i : tail
      end
      return params.values.first if params && !params.empty?
      return body if body && !body.empty?
      0
    end

    # scape.py transition_key: "{tmpl}|{METHOD}|{json.dumps(vkey, sort_keys=True)}|{persona}"
    def transition_key(tmpl, method, vkey, persona)
      "#{tmpl}|#{method.upcase}|#{dump_sorted(vkey)}|#{persona}"
    end

    # mirror Python json.dumps(x, sort_keys=True): object keys sorted, ", "/": " separators, and
    # ensure_ascii=True (escape non-ASCII to \uXXXX) — Ruby's to_json emits raw UTF-8 by default, so
    # without ascii_only a unicode body/param value yields a key that won't byte-match scape.py.
    def dump_sorted(v)
      case v
      when Hash
        inner = v.sort_by { |k, _| k.to_s }
                 .map { |k, val| "#{k.to_s.to_json(ascii_only: true)}: #{dump_sorted(val)}" }.join(", ")
        "{#{inner}}"
      when Array
        "[#{v.map { |e| dump_sorted(e) }.join(", ")}]"
      else
        v.to_json(ascii_only: true)
      end
    end

    def filter_headers(headers)
      headers.select { |k, _| KEEP_HEADERS.include?(k.to_s.downcase) }.transform_keys(&:downcase)
    end

    def harvest(rec)
      from_body = (rec[:status] && rec[:status] < 400) ? rec[:resp_body].to_s.scan(ID_PATTERN).flatten : []
      tail = rec[:path].split("/").last
      from_tail = tail && id_segment?(tail) ? [tail] : []
      (from_body + from_tail).reject { |s| s.nil? || s.empty? }
    end

    def build_paths(methods, params_by_tmpl, templates)
      templates.each_with_object({}) do |tmpl, acc|
        acc[tmpl] = methods[tmpl].each_with_object({}) do |m, ops|
          ps = params_by_tmpl[tmpl].map { |p| { "name" => p, "in" => "query" } }
          ops[m.downcase] = { "responses" => { "200" => { "description" => "ok" } }, "parameters" => ps }
        end
      end
    end
  end
end
