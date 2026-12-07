# Elixir / Phoenix

**Status: 🟡 preview (Tier 3) — the "universal scape" proof.** This is the framework that proves
the thesis: a **non-Python** app plugs into the **unchanged Python engine** via a thin recorder
that emits the same `hg.scape/v1` JSON.

> ✅ **Proven locally (2026-12-07).** A working proof-of-concept recorder lives in the research repo
> at [`../../integrations-research/phoenix`](../../integrations-research/phoenix) — its `run_spike.sh`
> records a scape from Elixir ExUnit tests and the unchanged Python engine evolves it to verified
> findings. What remains is productionising it (wrap real `%Plug.Conn{}`, ship as a Hex dep).

## How it will work
A small Hex package captures request/response pairs from your existing **ExUnit** controller/
request tests (wrapping `Phoenix.ConnTest` / `Plug.Conn`), then writes `scape.json`. The Action
uploads it and evolves it with the same oracles. We will **dogfood this on neurotic-hedgehogs.com
itself** (the site is Phoenix) — which doubles as the first case study.

## Planned test-step shape
```elixir
# test/support/hedgehogs_recorder.ex wraps conn responses when NH_SCAPE_RECORD=1
# mix test  →  scape.json  →  uploaded by the Action
```

```jsonc
// hedgehogs.json
{
  "framework": "phoenix",
  "test_command": "mix test",
  "personas": [ { "name": "alice" }, { "name": "bob" } ],
  "upload": true
}
```

The `hg.scape/v1` artefact is language-neutral — the recorder is the only Elixir-side code.
See [`../../plans/PRODUCT_STRATEGY_AND_FRAMEWORK_ROADMAP.md`](../../plans/PRODUCT_STRATEGY_AND_FRAMEWORK_ROADMAP.md).
