# Flask

**Status: ✅ GA** — record-from-tests via a native `flask.testing.FlaskClient` recorder.

Your existing Flask tests (anything driving `app.test_client()`) are **auto-detected and recorded** —
no app-code changes. The recorder captures each request/response and distils them into `hg.scape/v1`
(API surface synthesized from your traffic; no spec needed); the engine then evolves probes against it.

## Install
1. Copy `.github/workflows/hedgehogs.yml` and `hedgehogs.json` into your repo.
2. Give two real **low-privilege** persona logins (so cross-owner/BOLA is reachable); keep
   `"optimizer": "qd"`. See [`../CONFIG_REFERENCE.md`](../CONFIG_REFERENCE.md#finding-bola--bfla-the-flagship-api-bugs).
3. Add repo secret **`HEDGEHOGS_PROJECT_KEY`**.
4. (Recommended) run `nh doctor` once to confirm the setup is wired.
5. Open a PR.

## Finding BOLA/BFLA
Two non-admin personas owning distinct objects; expose ownership as `"owner_id"`; include a cross-owner
read in your tests. Full contract:
[`../CONFIG_REFERENCE.md`](../CONFIG_REFERENCE.md#finding-bola--bfla-the-flagship-api-bugs).

## Requires
The Flask recorder ships in the engine wheel bundled with `neurotic-hedgehogs/action@v1` — ensure you're
on the latest `@v1` (recorder landed 2026-12-07). Validated end-to-end against a seeded-bug Flask fixture.
