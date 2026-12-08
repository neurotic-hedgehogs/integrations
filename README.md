# Neurotic Hedgehogs — Integrations

Copy-paste configuration for wiring [neurotic-hedgehogs](https://neurotic-hedgehogs.com) into your
project. **Config only** — these are the files you drop into *your* repo, not boilerplate apps.

Every integration is two files: a GitHub Actions workflow (`.github/workflows/hedgehogs.yml`) and a
`hedgehogs.json`. Add the repo secret `HEDGEHOGS_PROJECT_KEY`, open a PR, and the 🦔 comment lands
with findings. The scape of your app **never leaves your runner** — only findings/metadata upload.

## Pick your stack

| Stack | Status | Folder | How it captures your API |
|-------|--------|--------|--------------------------|
| **pytest (any ASGI app)** | ✅ GA | [`pytest-record/`](pytest-record) | records a scape from your existing `TestClient` tests |
| **FastAPI** | ✅ GA | [`fastapi/`](fastapi) | record-from-tests, or in-process ASGI build |
| **Django** | ✅ GA | [`django/`](django) | native `django.test.Client` recorder (record-from-tests) |
| **Flask** | ✅ GA | [`flask/`](flask) | native `flask.testing.FlaskClient` recorder (record-from-tests) |
| **Phoenix (Elixir)** | ✅ GA | [`phoenix/`](phoenix) | native ExUnit/`ConnTest` recorder (`nh_recorder.ex`) |
| **Rails (Ruby)** | ✅ GA | [`rails/`](rails) | native `Rack::Test` / request-spec recorder (`nh_recorder.rb`) |
| **Next.js / React SPA** | ✅ GA | [`nextjs/`](nextjs) | native `fetch` recorder for your API routes (`nh_recorder.mjs`) |

- ✅ **GA** — tested end-to-end; copy and go.

Every framework is GA. The non-Python stacks ship a one-file recorder in their own language that
emits the same `hg.scape/v1` — each with transition-key serialization verified byte-for-byte against
the engine (including unicode `ensure_ascii` parity). Rails and Next.js are proven end-to-end against
seeded-bug fixtures; the Phoenix recorder is validated against a genuine `%Plug.Conn{}` (real
list-shaped headers, nested bodies, `null`, unicode) plus the scape→engine evolve path.

## Why only the recorder differs per stack
The engine produces a **language-neutral** HTTP transition table (`hg.scape/v1`). Oracles,
evolution, verification, pack replay and the dashboard all run on *that*. The only framework-coupled
component is the **recorder** that captures request/response pairs. So a new framework is "a thin
recorder that emits the same JSON", never an engine port — which is why the non-Python stacks need
**zero** Python engine changes. More at [neurotic-hedgehogs.com](https://neurotic-hedgehogs.com).

## Docs
- [`CONFIG_REFERENCE.md`](CONFIG_REFERENCE.md) — every `hedgehogs.json` field, canonically.
- [`PROD_E2E.md`](PROD_E2E.md) — the production acceptance test (fork the demo → PR → dashboard).

## How these configs are tested
Each GA integration is validated end-to-end against a seeded-bug fixture app through the exact
production pipeline (`neurotic-hedgehogs/action` → record a scape → evolve → verify), asserting that
real findings are produced with zero false positives on a patched baseline. A ✅ GA badge above means
that validation is green; 🟡 preview means the recorder is implemented but not yet validated against a
real app of that framework.
