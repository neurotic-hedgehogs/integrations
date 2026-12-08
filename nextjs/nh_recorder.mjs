// Node recorder: captures request/response pairs from Next.js integration/e2e tests and
// distils them into the engine's language-neutral `hg.scape/v1` artefact — the SAME JSON the
// Python engine already evolves. No Python engine change.
//
// In a real Next.js integration this wraps the `fetch` calls your route-handler tests already
// make (one `recordFetch` wrapper, or an afterEach in your test setup). Here the fixture drives
// a plain node:http server the same way. The hard part — which this reproduces faithfully — is
// the keying: transitionKey, valueKey and path templatisation must match the engine's scape.py
// exactly or lookups silently miss.
import { writeFileSync } from "node:fs";

const KEEP_HEADERS = ["content-type", "set-cookie", "access-control-allow-origin", "access-control-allow-credentials"];
const ID_PATTERN = /"(?:\w+_?id|id)"\s*:\s*"?([A-Za-z0-9_-]{4,})"?/g;

let RECORDS = [];
let PNAMES = [];

export function start(personaNames = []) {
  RECORDS = [];
  PNAMES = personaNames;
}

// Record one exchange. `reqHeaders`/`respHeaders` are plain objects (lowercase keys).
export function capture({ method, path, query = "", reqHeaders = {}, body = null, status, respHeaders = {}, respBody = "" }) {
  RECORDS.push({
    method: String(method).toUpperCase(), path, query: query || "",
    reqHeaders: reqHeaders || {}, body: body ?? null,
    status, respHeaders: respHeaders || {}, respBody: respBody ?? "",
  });
}

// Convenience: wrap a fetch(url, init) call, record it, and return the Response.
export async function recordFetch(url, init = {}) {
  const res = await fetch(url, init);
  const u = new URL(url);
  const respBody = await res.clone().text();
  const respHeaders = {};
  for (const [k, v] of res.headers) respHeaders[k.toLowerCase()] = v;
  // init.headers may be a plain object OR a Headers instance (the idiomatic fetch shape).
  // Object.entries(new Headers(...)) is [] — which would silently drop cookie/authorization and
  // collapse every request to the "anon" persona. Handle both shapes.
  const reqHeaders = {};
  const hentries = init.headers instanceof Headers ? [...init.headers] : Object.entries(init.headers || {});
  for (const [k, v] of hentries) reqHeaders[k.toLowerCase()] = v;
  let body = null;
  if (init.body) { try { body = JSON.parse(init.body); } catch { body = null; } }
  capture({
    method: init.method || "GET", path: u.pathname, query: u.searchParams.toString(),
    reqHeaders, body, status: res.status, respHeaders, respBody,
  });
  return res;
}

export function finalize(outPath = null) {
  outPath = outPath || process.env.NH_SCAPE_OUT || "scape.json";
  let pmap = {};
  const personas = [];
  const transitions = {};
  const harvested = [];
  const methods = {};
  const paramsByTmpl = {};

  for (const rec of RECORDS) {
    const [persona, np] = personaFor(rec.reqHeaders, pmap);
    pmap = np;
    if (!personas.includes(persona)) personas.push(persona);
    const params = rec.query ? parseQuery(rec.query) : null;
    const body = rec.body && Object.keys(rec.body).length ? rec.body : null;
    const tmpl = templatize(rec.path);
    const idParam = tmpl.includes("{id}") ? "id" : null;
    const vkey = valueKey(idParam, rec.path, params, body);
    const key = transitionKey(tmpl, rec.method, vkey, persona);
    if (!(key in transitions)) {
      transitions[key] = {
        status: rec.status,
        body: String(rec.respBody).slice(0, 2000),
        headers: filterHeaders(rec.respHeaders),
        elapsed_ms: 5.0,
      };
    }
    harvested.push(...harvest(rec));
    (methods[tmpl] ||= []);
    if (!methods[tmpl].includes(rec.method)) methods[tmpl].push(rec.method);
    for (const p of params ? Object.keys(params) : []) {
      (paramsByTmpl[tmpl] ||= []);
      if (!paramsByTmpl[tmpl].includes(p)) paramsByTmpl[tmpl].push(p);
    }
  }

  const templates = Object.keys(methods);
  const endpoints = templates.map((tmpl) => ({
    path: tmpl.replaceAll("{id}", "1"),
    template: tmpl,
    methods: methods[tmpl].sort(),
    params: (paramsByTmpl[tmpl] || []).sort(),
    id_param: tmpl.includes("{id}") ? "id" : null,
  }));

  const scape = {
    version: "hg.scape/v1",
    built_with_writes: true,
    recorded: true,
    spec: { openapi: "3.0.0", info: { title: "recorded (node)", version: "0" }, paths: buildPaths(methods, paramsByTmpl, templates) },
    endpoints,
    values: [],
    personas,
    harvested_ids: [...new Set(harvested)],
    transitions,
  };
  writeFileSync(outPath, JSON.stringify(scape));
  return scape;
}

// --- helpers (scape.py parity) ---

function parseQuery(qs) {
  const h = {};
  for (const pair of qs.split("&")) { const [k, v] = pair.split("="); h[k] = v ?? ""; }
  return h;
}

// attribute by auth fingerprint, first distinct creds -> persona[0], then [1]...
function personaFor(headers, pmap) {
  const fp = headers["authorization"] || headers["cookie"] || "";
  if (fp === "") return ["anon", pmap];
  if (fp in pmap) return [pmap[fp], pmap];
  const idx = Object.keys(pmap).length;
  const name = PNAMES[idx] || `user${idx + 1}`;
  return [name, { ...pmap, [fp]: name }];
}

function idSegment(s) { return /^-?\d+$/.test(s) || /^[0-9a-fA-F]{6,}$/.test(s); }

function templatize(path) {
  return path.split("/").map((s) => (s === "" ? "" : idSegment(s) ? "{id}" : s)).join("/");
}

function valueKey(idParam, path, params, body) {
  const tail = path.split("/").pop();
  if (idParam && tail) return /^-?\d+$/.test(tail) ? parseInt(tail, 10) : tail;
  if (params && Object.keys(params).length) return Object.values(params)[0];
  if (body && Object.keys(body).length) return body;
  return 0;
}

function transitionKey(tmpl, method, vkey, persona) {
  return `${tmpl}|${method.toUpperCase()}|${dumpSorted(vkey)}|${persona}`;
}

// JSON string with Python's ensure_ascii=True parity: escape every non-ASCII codepoint (>=0x80)
// to \uXXXX. JSON.stringify emits raw UTF-8, so without this a unicode body/param value (café,
// a name, an email) produces a transition key that does not byte-match scape.py → silent miss.
function jstr(s) {
  return JSON.stringify(s).replace(/[\u0080-\uffff]/g,
    (c) => "\\u" + c.charCodeAt(0).toString(16).padStart(4, "0"));
}

// mirror Python json.dumps(x, sort_keys=True): sorted object keys, ", "/": " separators.
function dumpSorted(v) {
  if (v === null) return "null";
  if (typeof v === "number" || typeof v === "boolean") return JSON.stringify(v);
  if (typeof v === "string") return jstr(v);
  if (Array.isArray(v)) return `[${v.map(dumpSorted).join(", ")}]`;
  const inner = Object.keys(v).sort().map((k) => `${jstr(k)}: ${dumpSorted(v[k])}`).join(", ");
  return `{${inner}}`;
}

function filterHeaders(headers) {
  const out = {};
  for (const [k, v] of Object.entries(headers)) if (KEEP_HEADERS.includes(k.toLowerCase())) out[k.toLowerCase()] = v;
  return out;
}

function harvest(rec) {
  const out = [];
  if (rec.status && rec.status < 400) {
    for (const m of String(rec.respBody).matchAll(ID_PATTERN)) out.push(m[1]);
  }
  const tail = rec.path.split("/").pop();
  if (tail && idSegment(tail)) out.push(tail);
  return out.filter((s) => s);
}

function buildPaths(methods, paramsByTmpl, templates) {
  const paths = {};
  for (const tmpl of templates) {
    const ops = {};
    for (const m of methods[tmpl]) {
      ops[m.toLowerCase()] = {
        responses: { "200": { description: "ok" } },
        parameters: (paramsByTmpl[tmpl] || []).map((p) => ({ name: p, in: "query" })),
      };
    }
    paths[tmpl] = ops;
  }
  return paths;
}
