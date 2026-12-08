# Phoenix (Elixir)

**Status: 🟡 preview** — record-from-tests via a native ExUnit/`Phoenix.ConnTest` recorder. The
recorder is implemented and keying is verified against the engine (including real `%Plug.Conn{}`
list-shaped headers, nested bodies, and JSON `null`), but it has **not yet been validated against a
real Phoenix application** — only a plain-map fixture. Known caveats before GA:
- Requires **OTP 27+** (uses the built-in `:json`); on older OTP, swap in `Jason`.
- Non-ASCII values in bodies/params are not yet `\uXXXX`-escaped to match the engine's `ensure_ascii`
  keying — unicode request data may not match. (Rails/Next.js already handle this.)
- Multi-param query value-key selection is order-sensitive; keep request tests to single-param queries.
- Persona attribution is by first-seen auth fingerprint — run persona walks in a deterministic order.

Your existing request tests are **recorded** and distilled into `hg.scape/v1` — the same
language-neutral transition table the engine evolves for every other framework. **Zero Python
engine changes**; the recorder is a single Elixir module you drop into `test/support`.

## Install
1. Copy `nh_recorder.ex` into `test/support/` (compiled with your test suite).
2. Wire it in **`test/test_helper.exs`** — start it before the run, write the scape after:
   ```elixir
   {:ok, _} = NhRecorder.start_link(["alice", "bob"])   # persona names, low-privilege first
   ExUnit.start()
   ExUnit.after_suite(fn _ -> NhRecorder.finalize() end) # honors $NH_SCAPE_OUT (set by the Action)
   ```
3. Capture each dispatched conn. In **`test/support/conn_case.ex`**, pipe the conn through
   `NhRecorder.capture/1` once (e.g. wrap `Phoenix.ConnTest.dispatch/5`, or add it to the request
   helper your tests already use). One line; no per-test changes.
4. Copy `.github/workflows/hedgehogs.yml` and `hedgehogs.json` into your repo; fill in two real
   **low-privilege** persona logins. Keep `"optimizer": "qd"`.
5. Add repo secret **`HEDGEHOGS_PROJECT_KEY`**. Open a PR → the 🦔 comment lands with findings.

The scape of your app **never leaves your runner** — only findings/metadata upload.

## Finding BOLA/BFLA
Two non-admin personas owning distinct objects; expose ownership as `"owner_id"`; include a
cross-owner read in a test (persona *alice* fetches *bob*'s object). Full contract:
[`../CONFIG_REFERENCE.md`](../CONFIG_REFERENCE.md#finding-bola--bfla-the-flagship-api-bugs).
Run `nh doctor` once to confirm personas authenticate and cross-owner objects are reachable.

## Requires
`neurotic-hedgehogs/action@v1` (the engine wheel evolves the recorded scape unchanged).
Validated against a seeded-bug plain-map fixture (doctor READY → BOLA + PII found). GA is gated on a
run against a real Phoenix suite plus the `ensure_ascii` fix noted above.
