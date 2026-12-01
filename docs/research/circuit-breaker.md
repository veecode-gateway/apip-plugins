# Research: a circuit breaker plugin

Status: research only. No plugin is planned for the bundle yet. Started 2026-12-01; the [ROADMAP](../../ROADMAP.md#research) links here.

**Decided 2026-12-01:** we will not fork [`dream11/kong-circuit-breaker`](https://github.com/dream11/kong-circuit-breaker). Fixing its defects would still leave the design flaws of the library it is built on, and those flaws are the circuit-breaking logic itself. If APIP gets a circuit breaker, it will be a new plugin of our own, and Dream11's code will serve only as a reference. This file keeps the review and the open questions so a spec can be written from them later.

Every claim carries one of three labels:

- **code**: read from source, with `file:line`;
- **measured**: observed in a run (none yet);
- **guessed**: inferred and not observed.

Source paths:

- `handler.lua`, `helpers.lua` and `schema.lua` are under `kong/plugins/circuit-breaker/` in `dream11/kong-circuit-breaker` @ `b01af3a40d28` (tag `v2.2.0`, 2025-08-13).
- `breaker.lua`, `factory.lua` and `utils.lua` are under `src/` in `dream11/lua-circuit-breaker` @ `1e73a4e2d6c8` (tag `v1.0.2`, 2022-01-27).
- Kong paths are in the kong fork at `3.10.0-veecode.12`.

## Why a circuit breaker at all

Kong OSS has no circuit breaker plugin. Passive health checks on an Upstream entity ([Kong docs](https://developer.konghq.com/gateway/traffic-control/health-checks-circuit-breakers/)) come closest. They have these limits:

- They need an Upstream entity, so they do nothing for a service that points straight at a hostname.
- They mark targets unhealthy, not routes: two routes on one upstream cannot have separate policies.
- They count failures, with no failure rate over a time window and no slow-call threshold.
- They have no half-open state. A target marked unhealthy by passive checks recovers only through active checks or by hand.

A plugin would complement them, not replace them.

**Open question:** does any APIP user need this now? Plugins with no user were skipped on 2026-11-30 ([`kong-spec-expose`, `late-file-log`](../../ROADMAP.md#summary)).

## The Dream11 plugin, reviewed 2026-12-01

340 lines of Lua in the plugin and 330 in the library. Both are MIT-licensed, copyright Sporta Technologies. GitHub's API reports no license for either repo, but each has a [`LICENSE`](https://github.com/dream11/kong-circuit-breaker/blob/master/LICENSE) file. The plugin uses the Kong 3.x plugin API, and upstream's CI runs Pongo on Kong `3.9.x` (code), so it probably loads on `veecode/kong` (guessed). Upstream activity: one feature PR merged in 2025 (per-consumer breakers), one PR open since 2025-02; the library has not changed since 2022.

### Defects in the plugin

- **One breaker per method and path, never removed** (code). The key is `<METHOD>_<path>` (`helpers.lua:21`, used at `handler.lua:47`). Each distinct path a client sends adds a breaker to every worker's table, and nothing evicts them, so random paths grow worker memory without limit. On a route such as `/users/{id}`, each id gets its own breaker, which never trips. The README says "a CB object for each route", which the code does not do.
- **The read timeout is capped at 2 s by default** (code). `handler.lua:54` writes `api_call_timeout_ms` (default `2000`) into `ngx.ctx.balancer_data.read_timeout`. That replaces the service's `read_timeout` (Kong's default is 60 s) on every request the plugin covers. The README does not say so.
- **DB-less and hybrid mode keep old settings** (guessed). Breakers are rebuilt only when a cache-invalidation event for the plugin's cache key arrives (`handler.lua:122`), which comes from Admin API writes. Since 2.0.0 the version is always 1 (`handler.lua:57`), so a reloaded declarative config should leave old thresholds in place until a restart.
- **Responses from other plugins count as successes** (code). Any status below 500 counts as a success (`handler.lua:24`), including a 429 from `rate-limiting`, which runs after this plugin (930 > 910). That dilutes the failure rate.
- **Priority from an environment variable** (`handler.lua:11`). nginx workers see only variables declared with `env`, and Kong's template declares none for it, so this likely never works (guessed).
- **Internal Kong APIs** (code): `ngx.ctx.balancer_data`, `kong.core_cache` for decoding `excluded_apis` (`helpers.lua:11`), and `kong.worker_events` for invalidation.
- **Smaller ones** (code):
  - `excluded_apis` is a JSON string, not a set.
  - `response_header_override` sets only `Content-Type`.
  - The default rejection status is `599`, which is not a standard status.
  - `access` writes into the plugin's configuration on every request (`handler.lua:57`).
  - The handler `VERSION` is `1.0.0` while the rock is `2.2.0`.
  - The specs need a 900-line copy of an old Kong nginx template.

### Defects in the library

- **State is per nginx worker** (code; the README says so). Each worker counts on its own, so with N workers each threshold is effectively multiplied by N.
- **Fixed windows, not sliding** (code). When a window expires, the breaker starts a new generation (`breaker.lua:87`, `breaker.lua:137`).
- **Results are lost at window boundaries** (code). A response whose request started in the previous generation is dropped (`breaker.lua:69`).
- **Half-open closes on a timer, with no evidence of recovery** (code). When the half-open period expires, the state goes to closed (`breaker.lua:88-90`).
- Time is `os.time` (`breaker.lua:14`), so one-second resolution; transitions are logged with `print` (code).
- Its rockspec's source is a `git://` URL, which GitHub no longer serves. Installs work only because luarocks.org has the `.src.rock` (checked 2026-12-01: HTTP 200).

### Documentation

The README explains the three states, the parameters and the caveats well (per-worker state, fixed windows, `min_calls_in_window`). It is wrong on the breaker key and silent on the timeout override. `docs/index.md` still documents the `version` field that 2.0.0 removed.

## A second opinion: the GPT spec

On 2026-12-01 a GPT model drafted a spec for a new plugin: a new engine in the plugin repo, state shared across workers in a `lua_shared_dict`, sliding windows of time buckets, half-open recovery based on evidence, slow-call detection, failure classification by origin, 503 by default, service- or route-scoped circuits, public PDK only, and an engine tested with an injectable clock and storage. It was not committed. The parts worth keeping are summarized here.

Its findings, checked against the code above:

- **Confirmed:** per-worker state; fixed windows; results lost at boundaries; half-open closing on a timer; internal APIs; failures classified only as status ≥ 500; 599; the read timeout used as a deadline.
- **Partly right:** "Kong-generated errors counted as backend failures". Kong's own 502 and 504 for an unreachable or slow upstream should count. The real bug is the reverse: responses from other plugins count as successes.
- **Missed:** the unbounded breakers per path, and DB-less configuration changes. A new design removes both.

What to change before using it as a spec:

- **Kong version:** it targets Kong 3.9.5; APIP runs `veecode/kong` `3.10.0-veecode.N`.
- **Shared memory provisioning** decides the design; see the next section.
- **Prometheus:** adding metrics from another plugin to Kong's `prometheus` plugin likely needs private APIs (guessed). Start with logs and `kong.ctx.shared`, and leave metrics for a later release.
- **Our conventions:** a plugin we write gets a full README ([PDR-0008](../pdr/0008-plugin-documentation.md)); PDR-0002's versioning covers forks and may need a rule for our own plugins; design notes go here and in PDRs, not in new docs in the plugin repo.
- **Scope:** six phases with performance and concurrency suites is weeks of work. The engine, the shared state and the Kong integration tests are the core.

## Shared state across workers

In OpenResty each nginx worker has its own Lua memory. The only memory all workers share is a `lua_shared_dict`, and a dict can only be declared in the nginx configuration at startup, never by a plugin at runtime. So a breaker whose state is shared across workers must use a dict Kong already declares, or one added to the configuration.

Kong 3.10 declares eleven (`kong/templates/nginx_kong.lua:15-27`). Two are candidates:

- `kong_rate_limiting_counters` (12 MB) is used only by `rate-limiting` and `response-ratelimiting` with their `local` policy (code). With prefixed keys it works with no setup. But both plugins share one memory budget: a full dict evicts the least recently used keys, so breaker state and rate-limit counters push each other out. The name is Kong's choice, not a public contract.
- `kong` (5 MB) holds Kong's own state, such as the plugin iterator sequence (`kong/runloop/plugins_iterator.lua:183`). Not for plugins.

A dict of our own needs no core patch. An operator sets `nginx_http_lua_shared_dict = apip_circuit_breaker 5m` in `kong.conf`, or the matching `KONG_*` variable. Shipping that line as a default in the APIP image is docker-kong work, and so an apip-parent ADR.

**Leaning (not decided):** a dict of our own, set by the operator and documented in the README. The plugin takes the dict name in its configuration, and logs loudly then fails open when the dict is missing. This leaves the image unchanged and keeps breaker state apart from rate-limit counters. Reusing `kong_rate_limiting_counters` is the fallback for zero setup. Either way the plugin must handle eviction.

## Open questions

1. Does an APIP user need a circuit breaker now?
2. Does `nginx_http_lua_shared_dict` injection declare the dict on `veecode/kong`, and how does the plugin behave when it is missing or full? A prototype settles both.
3. Which response sources count: does `kong.response.get_source()` tell an upstream response from a Kong proxy error (502, 504) and from another plugin's exit, in the `log` phase?
4. Are counts per logical request or per upstream attempt, given Kong's retries?
5. Which latency feeds slow-call detection (`kong.ctx`/`ngx.var` upstream timings), without changing the service's timeouts?
6. Can half-open admission be limited across workers with atomic dict operations alone (`incr` with an initial value), or does it need `resty.lock` and its phase limits?
7. How do circuits reset when the configuration or the entity changes, in both database and DB-less mode?
8. Metrics: is there a stable way to export to Prometheus, or only logs?
