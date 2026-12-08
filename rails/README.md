# Ruby on Rails

**Status: ✅ GA** — record-from-tests via a native `Rack::Test` / request-spec recorder.

Your existing RSpec request specs (or `ActionDispatch::IntegrationTest`) are **recorded** and
distilled into `hg.scape/v1` — the same language-neutral transition table the engine evolves for
every other framework. **Zero Python engine changes**; the recorder is a single Ruby file.

## Install
1. Copy `nh_recorder.rb` into `spec/support/` (or `test/`).
2. Wire it in **`spec/rails_helper.rb`** — start it, record each request, write the scape at the end:
   ```ruby
   require_relative "support/nh_recorder"
   RSpec.configure do |c|
     c.before(:suite) { NhRecorder.start(%w[alice bob]) }   # low-privilege personas first
     c.after(:each, type: :request) { NhRecorder.capture_rack(self) }
     c.after(:suite) { NhRecorder.finalize }                # honors $NH_SCAPE_OUT (set by the Action)
   end
   ```
   (`capture_rack` reads `last_request`/`last_response`; for `ActionDispatch` tests pass the fields
   to `NhRecorder.capture(...)` instead.)
3. Copy `.github/workflows/hedgehogs.yml` and `hedgehogs.json` into your repo; fill in two real
   **low-privilege** persona logins. Keep `"optimizer": "qd"`.
4. Add repo secret **`HEDGEHOGS_PROJECT_KEY`**. Open a PR → the 🦔 comment lands with findings.

The scape of your app **never leaves your runner** — only findings/metadata upload.

## Finding BOLA/BFLA
Two non-admin personas owning distinct objects; expose ownership as `"owner_id"`; include a
cross-owner read in a spec (persona *alice* fetches *bob*'s object). Full contract:
[`../CONFIG_REFERENCE.md`](../CONFIG_REFERENCE.md#finding-bola--bfla-the-flagship-api-bugs).
Run `nh doctor` once to confirm personas authenticate and cross-owner objects are reachable.

## Requires
`neurotic-hedgehogs/action@v1` (the engine wheel evolves the recorded scape unchanged).
Validated end-to-end against a seeded-bug Rack/Rails fixture (doctor READY → BOLA + PII found, zero
false positives on a patched baseline). Transition-key serialization is verified byte-for-byte against
the engine, including unicode (`ensure_ascii`) parity.
