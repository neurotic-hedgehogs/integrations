# FastAPI

**Status: ✅ supported (GA).** Two integration modes — pick one:

### Mode A — record from your tests (recommended)
If you have a pytest suite that uses FastAPI/Starlette `TestClient`, you need **no `app` path
at all**. The Action records a scape from the requests your own tests already make — no extra
boot, no DB writes beyond what your tests do. See [`../pytest-record`](../pytest-record).

### Mode B — in-process build (this folder)
No tests? The Action imports your app and drives it in-process over ASGI (read-only by default:
`GET`/`HEAD` only, zero DB writes). Point `app` at your FastAPI module.

## Install
1. Copy `.github/workflows/hedgehogs.yml` and `hedgehogs.json` into your repo.
2. Edit `hedgehogs.json`: set `app`, and give two real low-privilege test logins as personas
   (these let the probes test cross-user/BOLA access). See [`../CONFIG_REFERENCE.md`](../CONFIG_REFERENCE.md).
3. Add repo secret **`HEDGEHOGS_PROJECT_KEY`** (Dashboard → Keys).
4. Open a PR. The 🦔 comment lands with findings; the run appears on your dashboard.

## Finding BOLA/BFLA
These flagship bugs are persona-driven: configure **two non-admin owners** (alice, bob) who own
different objects, expose ownership as `"owner_id"`, and keep admin routes under `/admin`. Full
contract: [`../CONFIG_REFERENCE.md`](../CONFIG_REFERENCE.md#finding-bola--bfla-the-flagship-api-bugs).

## Notes
- `allow_writes: false` (default) is safe against any database. Set `true` only on an ephemeral
  CI database to let probes create objects for deeper BOLA coverage.
- The scape never leaves your runner — only findings/metadata are uploaded.
- The check **never blocks your build** (the gate always exits 0).
