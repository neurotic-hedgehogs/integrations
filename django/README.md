# Django

**Status: ✅ GA** — record-from-tests via a native `django.test.Client` recorder.

Your existing Django request tests (anything driving `django.test.Client`) are **auto-detected and
recorded** — no app-code changes, no separate boot, no DB writes beyond what your tests already do. The
recorder captures each request/response and distils them into the engine's `hg.scape/v1`; the engine
then evolves probe agents against it (no `app.openapi()` needed — the API surface is synthesized from
your traffic).

## Install
1. Copy `.github/workflows/hedgehogs.yml` and `hedgehogs.json` into your repo.
2. In `hedgehogs.json`, give two real **low-privilege** persona logins (so cross-owner/BOLA is reachable)
   and keep `"optimizer": "qd"` (the quality-diversity path + sweeps that actually find BOLA/BFLA).
   See [`../CONFIG_REFERENCE.md`](../CONFIG_REFERENCE.md#finding-bola--bfla-the-flagship-api-bugs).
3. Add repo secret **`HEDGEHOGS_PROJECT_KEY`**.
4. (Recommended) run `nh doctor` once to confirm personas authenticate and cross-owner objects are
   harvestable before trusting a run.
5. Open a PR.

## Finding BOLA/BFLA
Two non-admin personas with distinct owned objects; expose ownership as `"owner_id"`. For record-path
BOLA your tests should include a **cross-owner read** (alice fetching one of bob's objects) — a scape can
only judge access a persona actually attempted. Full contract:
[`../CONFIG_REFERENCE.md`](../CONFIG_REFERENCE.md#finding-bola--bfla-the-flagship-api-bugs).

## Requires
The Django recorder ships in the engine wheel bundled with `neurotic-hedgehogs/action@v1` — ensure you're
on the latest `@v1` (the recorder landed 2026-12-07). Validated end-to-end against a seeded-bug Django
fixture (`nh doctor` READY + record-from-tests finds the BOLA).
