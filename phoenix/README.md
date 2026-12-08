# Phoenix (Elixir)

**Status: ✅ GA** — record-from-tests via a native ExUnit/`Phoenix.ConnTest` recorder. Keying is
verified byte-for-byte against the engine on a genuine `%Plug.Conn{}` (real list-shaped headers,
nested bodies, JSON `null`, and unicode `ensure_ascii` parity). Two notes:
- Requires **OTP 27+** (uses the built-in `:json`); on older OTP, swap in `Jason`.
- Persona attribution is by first-seen auth fingerprint — run each persona's walk in a deterministic
  order (ExUnit randomizes test order), e.g. drive both personas within one test or set a fixed seed.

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
Validated against a seeded-bug fixture (doctor READY → BOLA + PII found) and against a genuine
`%Plug.Conn{}` for byte-for-byte keying parity (real-conn + unicode tests, both green).
