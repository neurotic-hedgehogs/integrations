# Next.js / React SPA

**Status: 🔵 roadmap (Tier 4) — needs a reframe.**

A Next.js/React app is **not** the attack surface — the HTTP API behind it is. We don't fuzz the
DOM. Two planned capture modes, both emitting the same `hg.scape/v1`:

1. **e2e recorder** — capture the XHR/`fetch` traffic during your Playwright/Cypress end-to-end
   runs (you drive the UI; we record the API calls it makes).
2. **HTTP-proxy recorder** — a recording proxy in front of the API during any test run. This also
   covers *any backend in any language* we don't yet have a native recorder for — a strategic
   escape hatch.

For Next.js **API routes / Route Handlers**, the proxy mode treats them as the API directly.

## Planned config shape
```jsonc
{
  "framework": "nextjs",
  "capture": "e2e",                      // or "proxy"
  "test_command": "npx playwright test",
  "api_base": "http://localhost:3000/api",
  "personas": [ { "name": "alice" }, { "name": "bob" } ],
  "upload": true
}
```
