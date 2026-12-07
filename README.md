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
| **Phoenix (Elixir)** | 🟡 preview (PoC ✅) | [`phoenix/`](phoenix) | ExUnit recorder — [working spike](../integrations-research/phoenix) proves the "universal scape" |
| **Rails (Ruby)** | 🟡 preview | [`rails/`](rails) | RSpec request-spec recorder planned |
| **Next.js / React SPA** | 🔵 roadmap | [`nextjs/`](nextjs) | e2e / HTTP-proxy capture planned |

- ✅ **GA** — tested end-to-end; copy and go.
- 🟡 **preview** — architecture proven; recorder in progress. READMEs are honest specs, not vapor.
- 🔵 **roadmap** — designed, not started.

## Why only the recorder differs per stack
The engine produces a **language-neutral** HTTP transition table (`hg.scape/v1`). Oracles,
evolution, verification, pack replay and the dashboard all run on *that*. The only framework-coupled
component is the **recorder** that captures request/response pairs. So a new framework is "a thin
recorder that emits the same JSON", never an engine port — which is why Phoenix and Rails need
**zero** Python engine changes. See
[`../plans/PRODUCT_STRATEGY_AND_FRAMEWORK_ROADMAP.md`](../plans/PRODUCT_STRATEGY_AND_FRAMEWORK_ROADMAP.md).

## Docs
- [`CONFIG_REFERENCE.md`](CONFIG_REFERENCE.md) — every `hedgehogs.json` field, canonically.
- [`PROD_E2E.md`](PROD_E2E.md) — the production acceptance test (fork the demo → PR → dashboard).

## How these configs are tested
The validation harness lives in the internal research repo:
`../integrations-research/harness/run_local.sh` runs the **exact production pipeline**
(`action/scripts/run.sh`) against fixture apps for every GA integration and asserts that real
findings are produced. A GA badge above means that harness is green.
