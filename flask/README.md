# Flask

**Status: 🟡 preview (Tier 2).** Flask is WSGI; the current recorder is ASGI-oriented.

A small **WSGI recorder** (middleware that captures request/response pairs from `app.test_client()`
runs) will emit the same `hg.scape/v1` the engine already evolves against — no engine change.

## Planned config shape
```jsonc
{
  "framework": "flask",
  "test_command": "pytest -q",
  "personas": [ { "name": "alice" }, { "name": "bob" } ],
  "upload": true
}
```
