# `hedgehogs.json` reference

The single source of truth for configuration. Zero-dependency JSON. Mirrors the engine's
`Config` schema (`src/neurotic_hedgehogs/config.py`).

## Minimal configs

Record-from-tests (no app path needed):
```json
{ "personas": [{ "name": "alice" }, { "name": "bob" }], "upload": true }
```

In-process FastAPI build:
```json
{ "app": "app/main.py", "personas": [ /* with login flows, below */ ], "allow_writes": false }
```

## Fields

| Field | Type | Default | Purpose |
|-------|------|---------|---------|
| `app` | string | — | Path to the FastAPI app module. In-process build only; auto-detected if omitted. |
| `personas` | list | `[]` | The distinct users probes act as. See **Personas** below. |
| `allow_writes` | bool | `false` | `false` = `GET`/`HEAD` only, zero DB writes (safe anywhere). `true` creates objects for deeper BOLA — **ephemeral CI DB only**. |
| `upload` | bool | `true` | POST the run bundle when `HEDGEHOGS_PROJECT_KEY` is set. |
| `api_url` | string | `https://neurotic-hedgehogs.com` | Dashboard ingest base. |
| `target` | string | `http://app.local` | Live-HTTP base URL. Unused in scape/record mode. |
| `budget` | int | `60` | Probes per agent episode. |
| `pop` | int | `24` | Evolution population (λ). |
| `mu` | int | `8` | Parents (ES). |
| `generations` | int | `20` | Evolution generations. |
| `sigma` | float | `0.3` | ES mutation scale. |
| `seed` | int | `0` | Determinism. |
| `optimizer` | string | `es` | Search strategy: `es` (default), `neat`, or the Quality-Diversity family `qd` / `cma-mae` / `seq-qd`. **`qd` is recommended for BOLA/BFLA** — it illuminates a behavior space (cross-owner reads × chain depth × persona) so stepping-stone exploits survive and recombine; the GA framework configs set it. `cma-mae` is a soft-archive QD variant; `seq-qd` adds sequence-space illumination. |
| `curriculum` | bool | `true` | Unlock harder oracles as generations progress. |
| `device` | string | `auto` | `auto`/`cpu`/`cuda`/`mps` (GPU path needs the `[gpu]` extra). |
| `scape` | string | — | Pre-built scape path (skips build). |
| `pack` | string | — | Pack file to replay (`nh gate`/`nh run`). |
| `spec_urls` | list | `/openapi.json`, `/swagger.json` | Where to read the API spec. |
| `entry_points` | list | `["/"]` | Live-crawl entry points. |
| `episodes` | int | `1` | Episodes per `nh run`. |

## Personas

Each persona is a user the probes authenticate as, so they can test cross-user / BOLA / BFLA access.

```json
{
  "name": "alice",
  "login": {
    "path": "/api/login",
    "method": "post",
    "body": { "email": "alice@yourapp.test", "password": "..." },
    "token_from": "cookie:session"
  },
  "headers": { "X-Tenant": "acme" }
}
```

- `token_from` — where the auth credential comes from after login: `cookie:<name>`,
  `header:<name>`, or `json:<field>`.
- In **record-from-tests** mode you usually give personas **by name only** — the recorder learns
  the login flow from the login calls your tests already make.
- Give **two** low-privilege users (not admins): cross-user access bugs need a second owner to
  prove "alice can read bob's data".

## Finding BOLA & BFLA (the flagship API bugs)

BOLA (cross-owner object access) and BFLA (cross-role function access) are the highest-value
findings — and they are **entirely persona-driven**. To make them reachable:

**Personas — two distinct, low-privilege owners.**
- Configure **exactly two non-admin users** (alice, bob) who **own different objects**.
- **Do _not_ add an admin/superuser as a probe persona.** BFLA is detected when a *non-admin*
  reaches an admin-only route; an admin legitimately getting 200 there would be a false positive.
- Each persona's login must return the user id so ownership can be compared. The engine reads
  `user_id` from the login JSON response (works regardless of `token_from`).

**What your app/responses need (the detection contract).**
- Object responses should expose ownership as **`"owner_id": <numeric-user-id>`**. BOLA fires when a
  persona gets `200` on an object whose `owner_id` ≠ their own id.
- Admin/privileged routes should live under a path containing **`/admin`** or **`/super`** and
  return `401` to anonymous — that's how BFLA is localised.

**Record-from-tests users, note this.** A scape can only *evaluate* access a persona actually
attempted. For record-path BOLA, your test suite should include a **cross-owner read** (alice
fetching one of bob's objects) — otherwise the transition isn't captured and BOLA can't be judged.
The in-process build path probes cross-owner automatically (it has the live app).
