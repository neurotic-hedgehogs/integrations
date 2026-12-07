# pytest-record (the headline onboarding)

**Status: ✅ supported (GA).** Framework-agnostic for any Python app whose tests use an
ASGI/WSGI `TestClient` (FastAPI, Starlette, Litestar, Flask's test client, Django's test client).

This is the lowest-friction path: **you already wrote the tests; we record the adversary's view
from them.** When `NH_SCAPE_RECORD=1`, the engine's pytest plugin wraps your `TestClient` and
captures every request/response pair, then distils them into the same `hg.scape/v1` artefact the
engine evolves against. No separate app boot. No DB writes beyond what your tests already make.
Coverage equals your test coverage — which is honest and improves as your tests do.

## Install
1. Copy `.github/workflows/hedgehogs.yml` and `hedgehogs.json` into your repo.
2. In `hedgehogs.json`, name your personas. The persona names should match the distinct
   authenticated users your tests log in as, so probes can reason about cross-user access.
   (You don't repeat the login flow here — the recorder learns it from your tests' login calls.)
3. Add repo secret **`HEDGEHOGS_PROJECT_KEY`**.
4. Open a PR.

## Finding BOLA/BFLA
Use **two non-admin personas** (alice, bob). For BOLA on the record path your tests must include a
**cross-owner read** (alice fetching one of bob's objects) — a scape can only judge access a persona
actually attempted. Full contract:
[`../CONFIG_REFERENCE.md`](../CONFIG_REFERENCE.md#finding-bola--bfla-the-flagship-api-bugs).

## Run it locally exactly as CI does
```bash
NH_SCAPE_RECORD=1 NH_SCAPE_OUT=scape.json NH_SCAPE_CONFIG=hedgehogs.json pytest -q
nh evolve --config hedgehogs.json --scape scape.json --pack pack.json --out runs/latest
```

## Why this is the strategic keystone
The recorder is the *only* framework-coupled component. Everything downstream (oracles,
evolution, verification, pack replay, dashboard) runs on the language-neutral scape. That's why
Django, Phoenix and Rails support is "write a thin recorder that emits the same JSON", not
"port the engine". See [`../../plans/PRODUCT_STRATEGY_AND_FRAMEWORK_ROADMAP.md`](../../plans/PRODUCT_STRATEGY_AND_FRAMEWORK_ROADMAP.md).
