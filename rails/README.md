# Ruby on Rails

**Status: 🟡 preview (Tier 3).** Same recorder pattern as Phoenix, once that proves out.

A small gem captures request/response pairs from your existing **RSpec request specs** (or
`ActionDispatch::IntegrationTest`), then writes `scape.json`. No engine change — the recorder is
the only Ruby-side code; everything downstream is the shared engine.

## Planned config shape
```jsonc
{
  "framework": "rails",
  "test_command": "bundle exec rspec spec/requests",
  "personas": [ { "name": "alice" }, { "name": "bob" } ],
  "upload": true
}
```
