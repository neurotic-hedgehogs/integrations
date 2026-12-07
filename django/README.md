# Django

**Status: 🟡 preview.** Highest-priority next framework (big Python-API audience, pytest already
works for part of the path).

## What works today
If your tests drive the app over **ASGI via `httpx`** (i.e. an `httpx.ASGITransport` against your
Django ASGI application, the same client FastAPI apps use), the existing recorder captures them —
use [`../pytest-record`](../pytest-record) unchanged.

## What's planned (the gap)
The common Django test path uses `django.test.Client`, which does **not** go through ASGI/httpx,
so the current recorder can't see those requests. A small **native Django recorder** (a wrapper
around `django.test.Client` / a WSGI middleware shim) will capture them and emit the same
`hg.scape/v1`. No engine change — only the recorder.

## Planned config shape
```jsonc
{
  "framework": "django",
  "test_command": "pytest -q",          // or "python manage.py test"
  "personas": [ { "name": "alice" }, { "name": "bob" } ],
  "upload": true
}
```

Track it in [`../../plans/PRODUCT_STRATEGY_AND_FRAMEWORK_ROADMAP.md`](../../plans/PRODUCT_STRATEGY_AND_FRAMEWORK_ROADMAP.md) (Tier 1).
