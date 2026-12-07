# Production end-to-end acceptance test

What "works in prod" means, and how to prove it. The local harness
(`../integrations-research/harness/run_local.sh`) covers everything **except** the upload + PR
comment, which need a real project key and a real PR.

## The full path
```
PR opened → Action boots → scape acquired (record-from-tests or in-process build)
          → evolve on this PR's scape → replay previous pack (regressions)
          → POST run bundle to https://neurotic-hedgehogs.com/api/v1/runs  (key-authed)
          → 🦔 PR comment posted → run appears on the dashboard
```

## Prod readiness — confirmed live (2026-12-07)
| Check | Result |
|-------|--------|
| `GET /api/v1/up` | `200 {"status":"ok","db":"up"}` |
| `POST /api/v1/runs` without key | `401` (ingest is auth-gated — correct) |
| Security headers | CSP, HSTS, X-Frame-Options DENY, nosniff, referrer-policy all present |

## The acceptance test (needs a project key)
1. Fork the **public seeded-bug demo repo** (built from `prod-e2e-app`, bugs E-1..E-8).
2. Add repo secret `HEDGEHOGS_PROJECT_KEY` (a card-on-file trial key from the dashboard).
3. Open a PR that touches the API.
4. **Assert:**
   - the 🦔 comment appears with the seeded bugs classified (BOLA/BFLA/IDOR/PII/logic),
   - a regression line if the pack diff changed,
   - the run shows on `https://neurotic-hedgehogs.com/dashboard`,
   - the check is **green** (we never block the build).

## Testing the upload locally (optional, needs a key)
Point a local run at prod with a real key — this is the only part the local harness skips:
```bash
export HEDGEHOGS_PROJECT_KEY=hg_...   # from the dashboard
cd ../integrations-research/fastapi           # any research boilerplate app
NH_API_URL=https://neurotic-hedgehogs.com bash ../../action/scripts/run.sh
# expect: "findings uploaded to the dashboard" + a /dashboard/runs/<id> URL
```
Don't commit the key. Prefer running it via a throwaway shell/env, never in a tracked file.
