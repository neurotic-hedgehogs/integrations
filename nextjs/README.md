# Next.js / React SPA

**Status: ✅ GA** — record-from-tests via a native `fetch` recorder for your API routes.

A Next.js/React app is **not** the attack surface — the HTTP API behind it is (Route Handlers,
`app/api/*`, or any backend the SPA calls). Your existing integration/e2e tests are **recorded**
and distilled into `hg.scape/v1` — the same language-neutral transition table the engine evolves
for every other framework. **Zero Python engine changes**; the recorder is a single ESM file.

## Install
1. Copy `nh_recorder.mjs` into your test folder (e.g. `test/`).
2. Wire it into your integration tests — `start()` once, use **`recordFetch` in place of `fetch`**,
   `finalize()` at the end:
   ```js
   import { start, recordFetch, finalize } from "./nh_recorder.mjs";
   start(["alice", "bob"]);                 // low-privilege personas first
   // ...drive your API via recordFetch(url, init) instead of fetch(url, init)...
   finalize();                              // honors $NH_SCAPE_OUT (set by the Action)
   ```
   For Playwright/Cypress e2e runs, call `recordFetch` from your API helper (you drive the UI; it
   records the API calls). Any `fetch`-based test runner works — no new dependency.
3. Copy `.github/workflows/hedgehogs.yml` and `hedgehogs.json` into your repo; fill in two real
   **low-privilege** persona logins. Keep `"optimizer": "qd"`.
4. Add repo secret **`HEDGEHOGS_PROJECT_KEY`**. Open a PR → the 🦔 comment lands with findings.

The scape of your app **never leaves your runner** — only findings/metadata upload.

## Finding BOLA/BFLA
Two non-admin personas owning distinct objects; expose ownership as `"owner_id"`; include a
cross-owner read in a test (persona *alice* fetches *bob*'s object). Full contract:
[`../CONFIG_REFERENCE.md`](../CONFIG_REFERENCE.md#finding-bola--bfla-the-flagship-api-bugs).
Run `nh doctor` once to confirm personas authenticate and cross-owner objects are reachable.

## Requires
`neurotic-hedgehogs/action@v1` (the engine wheel evolves the recorded scape unchanged).
Validated end-to-end against a seeded-bug Node/Next.js-routes fixture (doctor READY → BOLA + PII,
zero false positives on a patched baseline). Transition-key serialization is verified byte-for-byte
against the engine, including unicode (`ensure_ascii`) parity and `Headers`-instance capture.
