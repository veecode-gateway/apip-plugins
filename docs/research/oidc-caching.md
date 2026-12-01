# Research: caching provider data in apip-oidc

Status: research for [ROADMAP](../../ROADMAP.md) oidc improvement plan, item 5. Nothing here changes plugin behaviour. Decided on 2026-11-30: option B with short TTLs; see [Decisions](#decisions-2026-11-30).

Scope: `apip-plugin-oidc` `1.4.0.4-1` (`apip-oidc`), `lua-resty-openidc` `1.8.0-1`, on `veecode/kong:3.10.0-veecode.12`. Measured on 2026-11-30 through `apip-pongo`, on both strategies (`postgres` and `off`) with `nginx_worker_processes = 4`.

Every claim carries one of three labels:

- **measured**: observed in a spec run, with the numbers below;
- **code**: read from source, with `file:line`;
- **guessed**: inferred and not observed.

Source paths:

- `openidc.lua` is `lib/resty/openidc.lua` from the published rock `lua-resty-openidc-1.8.0-1.src.rock`.
- `handler.lua`, `utils.lua` and `schema.lua` are under `kong/plugins/apip-oidc/` in `apip-plugin-oidc`.
- Kong paths are in the kong fork at `3.10.0-veecode.12`.
- Kong Enterprise behaviour comes only from its public docs.

## Summary

- **Today nothing is cached** (measured). Kong declares none of openidc's four dicts, and the plugin builds a fresh options table per request (`utils.lua:47`).
  - Every bearer JWT request costs a discovery fetch and a JWKS fetch.
  - Every introspection request costs an introspection call.
  - With 100 ms of provider latency, a bearer JWT request takes 232 ms; with the dicts declared, 12.6 ms.
- **Declaring the dicts works through Kong's directive injection** (measured), both `nginx_http_lua_shared_dict` with chained values and `nginx_http_include`, in DB and DB-less mode. Bearer JWT then costs 1 discovery and 1 JWKS fetch per node, and about 12 ms per request with 100 ms of provider latency.
- **The `jwt_verification` cache is unsafe on 1.8.0** (measured).
  - With it declared, a token accepted on one route is accepted on any other `apip-oidc` route, even one with another audience or another provider.
  - On a cache hit, openidc skips the signature and the plugin's claim checks (`openidc.lua:1846-1907`).
  - It must stay off. The plugin should pass `jwt_verification_cache_ignore = true` now, since any operator who declares that dict is exposed today.
- **The introspection cache can never turn on** (measured).
  - The plugin's `introspection_cache_ignore` is a string that defaults to `"no"` (`schema.lua:59-63`), and openidc tests it for truthiness (`openidc.lua:1752`).
  - Fixing that alone would cache each token for its whole remaining lifetime, which is openidc's default.
- **The JWKS cache keeps a removed key working** (measured). openidc caches each key's PEM by `kid` for `jwk_expires_in` (default 24 h), so a key the provider drops from its JWKS keeps validating tokens until that entry expires.
- **An unknown `kid` refetches the JWKS on every request** (measured). That is 2 fetches per request without the dicts, 1 with them, and nothing rate-limits it.
- **Recommendation**:
  - cache discovery and JWKS in `kong.cache` from the plugin, with no nginx changes;
  - keep `jwt_verification` off;
  - make introspection caching opt-in with a short cap.

  Details are in [Recommendation](#recommendation).

## How each cache works in openidc 1.8.0

openidc reads and writes only `ngx.shared[<name>]` (`openidc.lua:103-120`). When the dict does not exist, `openidc_cache_get` returns nil and `openidc_cache_set` does nothing, with no log line at any level (code). A TTL of 0 or less is never stored (`openidc.lua:105`, code).

| Cache | Call sites | Key | TTL | Option the plugin passes today |
| --- | --- | --- | --- | --- |
| `discovery` | `openidc_discover` (`openidc.lua:554-589`), reached from every function that needs an endpoint through `openidc_ensure_discovered_data` (`:592`) | discovery URL | `opts.discovery_expires_in`, default 86400 s (`:577`) | none |
| `jwks`, whole document | `openidc_jwks` (`:728-764`) | `jwks_uri` | `opts.jwk_expires_in`, default 86400 s (`:755`, called with it at `:903`) | none |
| `jwks`, one PEM per key | `openidc_pem_from_jwk` (`:883-941`) | `jwks_uri .. "#" .. kid` | `opts.jwk_expires_in`, default 86400 s (`:939`) | none |
| `introspection` | `openidc.introspect` (`:1769-1844`) | `cache_segment, endpoint, client_id, "secret"/"no-client_secret" : token` (`:1744-1749`) | `exp - now`, capped by `opts.introspection_interval` when above 0 (`:1825-1839`); `opts.introspection_expiry_claim` picks the claim | `introspection_cache_ignore`, as a string |
| `jwt_verification` | `openidc.jwt_verify` (`:1880-1913`) | `cache_segment, public_key, symmetric_key, none-alg flag, expected algs : token` (`:1846-1856`) | `exp - now`, or 120 s without `exp` (`:1895`) | none |

Notes:

- The README documents `opts.jwks_expires_in`, but the 1.8.0 code reads `opts.jwk_expires_in` (`openidc.lua:903, 939`, code). Use the code's name.
- Keys and providers:
  - `discovery` and `jwks` are keyed by URL, so plugin instances with different providers never share entries (code).
  - The `introspection` key includes the endpoint and `client_id`, so different providers or clients don't mix either (code).
  - The `jwt_verification` key contains neither the provider nor the claim checks; see [below](#the-jwt_verification-cache-question-4).
- Negative results:
  - Introspection caches only `active: true` answers that carry the expiry claim. Errors and `active: false` are not cached (`openidc.lua:1815-1840`, code).
  - Failed discovery and JWKS fetches are not cached (code).
- `openidc_ensure_discovered_data` replaces `opts.discovery` with the fetched table (`openidc.lua:592-603`, code). This would cache discovery for the life of a reused `opts` table, but the plugin builds a new one per request (`utils.lua:47-92`, `handler.lua:74-81`), so it never helps (measured: one discovery fetch per bearer request).
- `openidc.invalidate_caches()` flushes all four dicts (`openidc.lua:133-138`, code). The plugin never calls it.

### Key rotation (question 2)

`openidc_pem_from_jwk` first looks up the PEM by `jwks_uri#kid`. On a miss it reads the JWKS, from the cache when the dict exists. If the `kid` is not in it, it fetches the JWKS again with `force = 1`, bypassing the cache (`openidc.lua:902-914`, code). So:

- A **new key** works on its first token, with or without the dicts. Measured: 1 JWKS fetch in both cases.
- A **removed key** keeps working while its PEM is cached. Measured: with the `jwks` dict, a token signed with a key no longer in the JWKS got 200 and the provider saw no request. Without it, 401.

  Default exposure: 24 h after the provider drops a compromised key.
- An **unknown `kid`** costs a forced refetch on every request, with no rate limit.

  | Dicts | JWKS fetches for 10 tokens with unknown `kid`s | Discovery fetches |
  | --- | --- | --- |
  | absent | 20 | 10 |
  | `jwks` declared | 10 | 0 |

  Anyone can send such tokens, so each request turns into a provider call (measured). The dicts halve this, but neither setup bounds it.

### Revocation and introspection (question 3)

- **With the dict and caching on**, a revoked token keeps working until its `exp` unless `introspection_interval` caps the TTL (`openidc.lua:1825-1839`, code). openidc's default interval is 0, which means no cap.
- **Only active answers are cached** (code), so a token that was already inactive at its first check is never let through by the cache.
- **The TTL never outlasts the token's `exp`** (code), as long as `introspection_expiry_claim` stays at its default `exp`; any other claim is used as a raw TTL (`openidc.lua:1829-1832`). When the answer lacks the expiry claim, nothing is cached at all.
- **Today none of this applies to apip-oidc** (measured):
  - `introspection_cache_ignore` defaults to the string `"no"`, which is truthy, so the cache is skipped even with the dict declared;
  - 20 requests made 20 introspection calls in every variant;
  - setting it to `"yes"` skips the cache too, since that string is just as truthy (code).

### The `jwt_verification` cache (question 4)

On a cache hit, `jwt_verify` returns the cached payload and checks only `exp` (`openidc.lua:1880-1912`, code). It skips:

- the signature;
- the claim spec the caller passed.

The key covers only `cache_segment`, the static keys and the expected algorithms (`openidc.lua:1846-1856`). The plugin passes no static key and no segment (`handler.lua:74-81`), so every `apip-oidc` instance with the same `bearer_jwt_auth_signing_algs` shares one key space.

Measured with two fake providers and three routes:

| Request, same token signed by provider 1 for audience `kong` | Dicts absent | All four dicts | `discovery` + `jwks` only |
| --- | --- | --- | --- |
| route A: provider 1, audience `kong` | 200 | 200 | 200 |
| route B: provider 1, audience `other` | 401 | **200** | 401 |
| route C: provider 2, audience `kong` | 401 | **200** | 401 |

So on 1.8.0 a declared `jwt_verification` dict lets a token pass routes whose audience or issuer it does not match. That holds whatever the plugin's claim spec says.

The 1.9.0 ChangeLog entry ("do not use the shared JWT verification cache for bearer JWT validation calls that pass additional claim validators", upstream `ChangeLog`) fixes exactly this. It is not in 1.8.0 (code), and ROADMAP item 6 explains why 1.9.x is blocked.

`discovery` and `jwks` are safe here: their keys include the URL.

Exposure today:

- Our images declare no `jwt_verification` dict, so they are not exposed (code: `kong/templates/nginx_kong.lua:15-27`).
- An operator who adds it, as the openidc README suggests, is exposed.

## Kong's own caches (question 5)

- **What `kong.cache` and `kong.core_cache` are.** `kong.resty.mlcache` instances with three levels (code: `kong/cache/init.lua:94-118`, `kong/global.lua:247-298`):
  - L1 is a per-worker LRU;
  - L2 is a per-node shared dict: `kong_db_cache` or `kong_core_db_cache`, sized by `mem_cache_size` (default 128m), each with a `_miss` dict for negative entries;
  - L3 is the callback.

  A resty-lock in `kong_locks` makes concurrent misses on one node fetch once.
- **Invalidation in DB mode.** Entity changes call `cache:invalidate(key)`. That runs locally through worker events and on other nodes through cluster events, polled every `db_update_frequency` (default 5 s) (code: `kong/cache/init.lua:136-158, 250-263`). Keys a plugin invents expire only by TTL, unless it invalidates them itself.
- **Invalidation in DB-less and hybrid mode.**
  - The cache TTLs are forced to 0, that is no expiry (`kong/global.lua:253-256, 279-282`).
  - Both caches are purged whenever a new declarative config is loaded (`kong/db/declarative/import.lua:500-501`, `kong/runloop/handler.lua:749-750`).
  - An explicit per-call `ttl` in `kong.cache:get(key, { ttl = ... })` still applies (code: `check_opts` in `kong/resty/mlcache/init.lua:514`).
- **Scope.** Nothing spans nodes except invalidation events in DB mode (code):
  - L1 is per worker;
  - L2 and the openidc dicts are per node.
- **Separate from openidc's dicts?** Yes (code). openidc hard-codes `ngx.shared.discovery` and the rest, and there is no option to give it another store without patching it.
- **Can the plugin feed openidc from `kong.cache`?**
  - Discovery: yes. `opts.discovery` may be a table (`openidc.lua:592-603`).
  - JWKS: not as a JWKS. openidc takes no JWKS from `opts`, but it takes a PEM in `opts.public_key` and then skips the JWKS lookup (`openidc.lua:1006-1018`). The plugin can pick the key by `kid`, cache the PEM in `kong.cache` and pass it.
  - Introspection: not through openidc. The plugin can look up `kong.cache` before calling `openidc.introspect` and store the result after it.

## Cost today, per flow (question 6)

Method: spec `spec/apip-oidc/30-provider_requests_spec.lua` in `apip-plugin-oidc`.

- A Kong `http_mock` proxy sits in front of the `mockoauth2` Pongo dependency and logs every request. It passes the `Host` header through, so the provider advertises the proxy in every endpoint and all of Kong's provider calls are counted.
- Each flow uses its own issuer, so one flow's cache entries don't serve another.
- N = 20 requests, each on a new connection.
- The spec asserts the counts, so it can serve as a regression check for the eventual change.

### Requests reaching the provider (measured)

Identical on `postgres` and `off`, and identical for both ways of declaring the dicts.

| Flow | Endpoint | Dicts absent | Dicts declared |
| --- | --- | --- | --- |
| Code flow, first login (redirect plus callback) | discovery | 2 | 1 |
| | token | 1 | 1 |
| | jwks | 1 | 1 |
| | userinfo | 1 | 1 |
| | authorize (the browser, not Kong) | 1 | 1 |
| Code flow, 20 requests with the session | all | 0 | 0 |
| Bearer JWT, 20 requests | discovery | 20 | 1 |
| | jwks | 20 | 1 |
| Introspection, 20 requests (`introspection_endpoint` set) | introspect | 20 | 20 |

Inferred from code, not measured:

- Access-token renewal in the code flow adds a discovery fetch and a token call, since `openidc_access_token` calls `ensure_config` (`openidc.lua:1428-1440`). The spec's tokens live 300 s, so renewal never ran.
- Without `introspection_endpoint`, introspection would also fetch discovery on every request (`openidc.lua:1729-1741`).

### Added latency (measured)

Mean time per proxied request, 20 requests:

| Flow | No delay, absent | No delay, declared | 100 ms delay, absent | 100 ms delay, declared |
| --- | --- | --- | --- | --- |
| Code flow with session | 1.2 ms | 1.2 ms | 1.8 ms | 1.5 ms |
| Bearer JWT | 2.0 ms | 0.8 ms | 232 ms (postgres), 223 ms (off) | 12.6 ms |
| Introspection | 1.5 ms | 1.4 ms | 119 ms | 115 ms |

The 12.6 ms with the dicts is the first request's two fetches (about 200 ms) spread over 20. Every later request costs under 2 ms (inferred from the counts).

## Declaring the dicts (question 7)

- **Kong config injection**: `nginx_http_lua_shared_dict = "discovery 1m; lua_shared_dict jwks 1m; ..."` (env `KONG_NGINX_HTTP_LUA_SHARED_DICT`).
  - How it works (code): one `nginx_http_*` key renders as one `name value;` line, pasted as-is (`kong/conf_loader/parse.lua:943-961`, `kong/templates/nginx_kong.lua:41-44`). Several dicts therefore need a value chained with `; lua_shared_dict`.
  - Measured: works on `postgres` and `off`.
  - Risk: the chained form is a trick that Kong documents only for `nginx_proxy_add_header` (Kong support article "How to inject the same nginx directive with multiple different values"). An operator who sets the key for another dict replaces ours unless they chain both.
- **`nginx_http_include`** pointing at a file of `lua_shared_dict` lines.
  - Measured: works on `postgres` and `off`.
  - Risk: also a single key, so an operator's own include replaces ours.
- **Template patch in the kong fork**: four lines next to Kong's own dicts in `kong/templates/nginx_kong.lua`.
  - Not measured; the same nginx mechanism as above.
  - Most robust for operators: nothing to configure, nothing to override.
  - It is a core patch under ADR-0005: it needs a written justification and an entry in the UPSTREAM-SYNC conflict table, and upstream edits this block from time to time.

Common to all three:

- **Sizing** (guessed, not measured; openidc README examples are 1m for `discovery` and `jwks`, 10m for `introspection` and `jwt_verification`):
  - A discovery document is a few KB and a PEM about 0.5 KB, so 1m holds hundreds of providers and keys.
  - `introspection` grows with live tokens, at roughly 1 to 2 KB per token, so 10m holds a few thousand. When full, LRU eviction only costs extra provider calls.
- **Hybrid mode**: the directives are node configuration, so data planes must carry them. Control planes don't proxy and don't need them (guessed).
- **Outside our images**: an operator must add the directive themselves. Otherwise they silently get today's behaviour, because openidc logs nothing when a dict is missing (code).

## Reference points (question 8)

**Kong Enterprise `openid-connect`** (public docs on developer.konghq.com, plugin page and configuration reference):

- `cache_introspection`, `cache_tokens` and `cache_user_info` all default to `true`.
- `cache_ttl` defaults to 3600 s and is used when the object has no expiry. `cache_ttl_max`, `cache_ttl_min`, `cache_ttl_neg` and `cache_ttl_resurrect` exist, with no defaults listed.
- Discovery and JWKS live in Kong's database (DB mode) or in worker memory (DB-less), with `db_cache_ttl` as TTL (default 0, no expiry). Rediscovery happens when data is missing, throttled by `rediscovery_lifetime` (default 30 s).
- The docs found don't say whether an unknown `kid` triggers rediscovery, or whether the introspection cache is bounded by `exp`.

It is a different model (database plus Kong cache, throttled rediscovery), and it supports moving caching into Kong's own cache rather than nginx dicts. No Enterprise source was read.

**OSS forks**:

- `nokia/kong-oidc` and `revomatico/kong-oidc` declare no dicts and don't use `kong.cache`. Their READMEs promise "server-wide caching" that only happens if the operator declares the dicts.
- revomatico passes `introspection_cache_ignore` through like we do.

## Plugin behaviour when caching is unavailable (question 9)

- **Warn once when the dicts are missing.** Under the dicts design, yes: a `WARN` once per worker at `init_worker` naming the missing dicts. Today the loss is silent.

  Under the `kong.cache` design there is nothing to warn about. A missing `jwt_verification` dict is the desired state.
- **Cache discovery itself.** Yes. It is the cheapest, safest half of the bearer cost, it needs no nginx change, and it works for every operator.

## Options

| Option | What changes | Where | Pros | Cons | Effort |
| --- | --- | --- | --- | --- | --- |
| A. Declare openidc's dicts | `discovery`, `jwks`, optionally `introspection` (never `jwt_verification`). Plugin passes `discovery_expires_in`, `jwk_expires_in`, `introspection_interval`, `cache_segment`, `jwt_verification_cache_ignore = true` | docker-kong image or kong fork template (apip-parent ADR), plus plugin | Uses upstream's caching as designed | Needs nginx config, so operators outside our images get nothing; single-key injection is fragile; no bound on unknown-`kid` refetches; removed keys live for `jwk_expires_in` | Small plugin change plus an apip-parent ADR |
| B. `kong.cache` in the plugin | Plugin caches the discovery doc (passes a table) and PEMs by `kid` (passes `public_key`); throttles JWKS refetches; optional introspection cache around `openidc.introspect` | plugin only | Works everywhere, DB and DB-less, no nginx or apip-parent change; Kong's convention for plugin caches; DB-less config reloads purge it; can throttle unknown-`kid` refetches | More plugin code to own (JWK to PEM via `lua-resty-openssl`, `kid` selection); diverges from openidc's caching | Medium |
| C. Discovery in `kong.cache`, the rest as in A | Plugin caches discovery; JWKS through openidc's `jwks` dict when present | plugin, plus an apip-parent ADR for JWKS | Halves bearer cost with no config | Two mechanisms; JWKS still needs nginx config | Small, plus an ADR |

Each option still needs:

- **Hardening now (any option)**: pass `jwt_verification_cache_ignore = true` from the plugin, in both `bearer_jwt_verify` paths (`handler.lua:37, 104`). One line; it removes today's exposure for operators who declare the dict.
- **The introspection string bug**: fix it together with ROADMAP item 3 (booleans), never on its own. Making the field work without a TTL cap would switch on full-lifetime caching for anyone with the dict declared.

## Recommendation

Option B, in four plugin-only steps. Each step is a separate release, and the counts above become its assertions.

1. **Hardening, now**: pass `jwt_verification_cache_ignore = true`. No config field.
2. **Discovery** in `kong.cache`, keyed by discovery URL.
3. **JWKS**: cache each key's PEM by `jwks_uri` and `kid` in `kong.cache` and pass it as `public_key`.
   - On an unknown `kid`, refetch the JWKS at most once per `jwks_refresh_min_interval` per node; otherwise reject without calling the provider.
   - Removed keys then live at most `jwks_cache_ttl`.
4. **Introspection**: opt-in cache in `kong.cache`.
   - Key: a hash of endpoint, `client_id` and token.
   - TTL: `min(introspection_cache_ttl, exp - now)`.
   - Only `active: true` answers are cached.

Proposed defaults:

| Cache | Default | Proposed field (0 turns it off) | Why this default |
| --- | --- | --- | --- |
| discovery | on, 3600 s | `discovery_cache_ttl` | Shorter than openidc's 86400 s, so a provider's endpoint changes reach Kong within the hour. One fetch per node per hour is negligible. No security exposure: the URL is configuration, and the cached data is public |
| JWKS (PEM per `kid`) | on, 3600 s | `jwks_cache_ttl` | Shorter than openidc's 86400 s because a removed key stays valid for the whole TTL (measured). One fetch per node per hour is negligible. Kong EE keeps keys until rediscovery, so 1 h is stricter |
| JWKS refetch on unknown `kid` | at most once per 30 s per JWKS URL and node | `jwks_refresh_min_interval` | A new key works on its first token (measured), and a flood of unknown `kid`s costs one call per 30 s instead of one or two per request. 30 s matches Kong EE's `rediscovery_lifetime` default |
| introspection | off; 60 s is the suggested value when turned on | `introspection_cache_ttl` | A cached answer keeps a revoked token working for the TTL; the operator must choose that. When set, the TTL never exceeds `exp`, and inactive answers are never cached |
| `jwt_verification` | off, not configurable | none | Bypasses audience and issuer checks on 1.8.0 (measured). Revisit after the 1.9.x upgrade (ROADMAP item 6) |
| userinfo, token endpoint | not cached | none | Called only at login and renewal; the session already carries the result (measured: 0 provider calls per request with a session) |

Other choices:

- **Dict sizes**: none needed. Everything lives in `kong_db_cache`, which is sized by `mem_cache_size` (128m by default) and evicts LRU.
- **Operators outside our images**: identical behaviour, with nothing to configure.
- **Warnings**: none are needed under this design.

If you prefer option A, the defaults stay the same, expressed as openidc options:

- `discovery_expires_in = 3600`;
- `jwk_expires_in = 3600`;
- `introspection_interval` equal to the opt-in TTL;
- `cache_segment` = plugin id;
- `jwt_verification_cache_ignore = true`;
- dicts `discovery 1m`, `jwks 1m`, `introspection 10m`, declared through the kong fork template.

The unknown-`kid` refetch then stays unbounded.

### apip-parent ADR proposal (only for options A and C)

Title: "Declare lua-resty-openidc shared dicts in the APIP nginx template".

- **Decision**: add `lua_shared_dict discovery 1m; jwks 1m; introspection 10m;` to `kong/templates/nginx_kong.lua`, and not `jwt_verification`.
- **Why a core patch and not `KONG_NGINX_HTTP_LUA_SHARED_DICT` in the image**: an operator's own value would silently replace the image's.
- **Cost**: one entry in the UPSTREAM-SYNC conflict table.

This document doesn't edit apip-parent.

## Decisions (2026-11-30)

The maintainer delegated the choice and asked for short TTLs.

1. **Hardening ships first**, as its own patch release: the plugin passes `jwt_verification_cache_ignore = true`.
2. **Option B**: caching lives in the plugin, in `kong.cache`. There is no nginx change and no apip-parent ADR.
3. **Short TTLs**: discovery 3600 s and JWKS 3600 s, both shorter than openidc's 86400 s. Unknown `kid` refetches are limited to one per 30 s.
4. **Introspection caching stays opt-in**, with 60 s suggested. It stays off by default, despite the short-TTL preference, because any default keeps revoked tokens working for that long without the operator choosing it.
5. **The `introspection_cache_ignore` fix goes into ROADMAP item 3**, the breaking schema release. It is replaced there by `introspection_cache_ttl`.

## Measurement specs

In `apip-plugin-oidc`, measurement only, no behaviour change:

- `spec/apip-oidc/30-provider_requests_spec.lua`: request counts per flow and endpoint. `PROVIDER_DELAY_MS` adds provider latency; the delay run above edited its default to 100 instead of passing the variable, since Pongo's handling of extra variables was not checked.
- `spec/apip-oidc/31-provider_keys_spec.lua`: new key, removed key, unknown `kid`, and cross-route `jwt_verification` acceptance, against two fake providers whose JWKS it rewrites.
- `.pongo/mockoauth2.yml` gains three issuers for the counts, and `spec/fixtures/mock_provider.lua` takes a provider base.

Full suite after these changes: 154 tests passed, lint clean (measured).
