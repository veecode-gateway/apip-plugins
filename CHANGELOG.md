# Changelog

Each entry is a release of the `apip-plugins` meta-rock: the plugin rocks that changed and the APIP image versions the set was tested against.

## Withdrawn versions

- 2026-11-30: `apip-plugin-mtls-auth` `1.0.0.1-1` deleted from luarocks.org by hand: it was replaced by `apip-plugin-mtls` in `0.2.0` (PDR-0007 decision 3). docker-kong had already moved its pin to `0.3.0-1`, and no APIP release shipped a bundle that pins the old rock. `apip-plugins` `0.1.0-1` and `0.1.1-1` pinned it, so `0.1.1-1` no longer installs (`0.1.0-1` was already withdrawn). The rock's tag and GitHub release stay.
- 2026-11-29: `0.0.0-1` and `0.1.0-1` deleted from luarocks.org by hand, because they installed this repo's files into APIP images (see `0.1.1`). Their tags and GitHub releases stay. They were deleted while docker-kong still pinned `0.1.0-1`, before PDR-0004 decision 8 allows; image builds fail until that pin moves to `0.1.1-1`.

## 1.0.1

Tested on APIP 3.10.0-veecode.12.

- `apip-plugin-oidc` `1.4.0.6-1` → `1.4.0.7-1` ([changelog](https://github.com/veecode-gateway/apip-plugin-oidc/blob/v1.4.0.7/CHANGELOG.md)): documentation only, the README rewritten as the reference.

## 1.0.0

Tested on APIP 3.10.0-veecode.12. **Breaking:** `apip-oidc`'s configuration changes incompatibly, hence the major version ([PDR-0002](docs/pdr/0002-naming-and-versioning.md)). No APIP release shipped an earlier bundle with `apip-oidc`; in DB mode, delete and recreate existing `apip-oidc` plugins rather than upgrading them in place.

- `apip-plugin-oidc` `1.4.0.4-1` → `1.4.0.6-1` ([changelog](https://github.com/veecode-gateway/apip-plugin-oidc/blob/v1.4.0.6/CHANGELOG.md)), through `1.4.0.5-1`, which is not in any bundle:
  - **Security** (`1.4.0.5`): mitigations for `lua-resty-openidc` 1.9.x fixes that 1.8.0 lacks. The `jwt_verification` cache, which let a token pass routes for another audience or provider when its dict was declared, is never used; introspection answers need a boolean `active = true`; ID tokens whose `aud` is neither a string nor a list get 401.
  - **Breaking** (`1.4.0.6`): booleans for the `"yes"`/`"no"` flags, enumerated values checked, `discovery` without a default, `redirect_uri` required when the plugin can start a login, `response_type` and `introspection_cache_ignore` removed, vault references for the secrets.
  - Provider data cached in `kong.cache`: a bearer JWT costs 1 discovery and 1 JWKS fetch per node and hour instead of both on every request; unknown key ids refetch at most once per 30 s; introspection caching is opt-in (`introspection_cache_ttl`).
  - `consumer_claim` maps the user to a Kong consumer; `session_storage` keeps login sessions in `shm` or Redis, so logout revokes them.

## 0.7.0

Tested on APIP 3.10.0-veecode.12. Hardens `apip-oidc`.

- `apip-plugin-oidc` `1.4.0.3-1` → `1.4.0.4-1` ([changelog](https://github.com/veecode-gateway/apip-plugin-oidc/blob/v1.4.0.4/CHANGELOG.md)):
  - **Security:** `apip-oidc` removes the identity headers it sets (`X-Userinfo`, `X-Access-Token`, `X-ID-Token`, `header_names`) from the incoming request (RFC 9700, section 4.13). Before, a client could send its own, for example on a path in `filters`, and the upstream received them.
  - `session_secret` defaults to a random secret stored with the plugin's configuration, so login sessions work on every worker without setting it. Several DB-less nodes serving the same logins still need an explicit one.

## 0.6.0

Tested on APIP 3.10.0-veecode.12. Fixes `session_secret` in `apip-oidc`.

- `apip-plugin-oidc` `1.4.0.2-1` → `1.4.0.3-1`: `session_secret` works; before, every request on a route with it failed with a 500. Set it for the authorization code flow, or each nginx worker uses its own session key. The plugin is now also tested against a fake OpenID provider ([changelog](https://github.com/veecode-gateway/apip-plugin-oidc/blob/v1.4.0.3/CHANGELOG.md)).

## 0.5.0

Tested on APIP 3.10.0-veecode.12. Adds `apip-oidc-acl`.

- `apip-plugin-oidc` `1.4.0.1-1` → `1.4.0.2-1`: adds `apip-oidc-acl`, which allows or denies requests by the user's roles. **Security:** it decides on the claims `apip-oidc` authenticated, not on the `X-Userinfo` header; upstream's `oidc-acl` let a client that sent its own header pass on any request `oidc` did not authenticate. Also a configurable `roles_claim` and a working `blacklist`. Enable it with `KONG_PLUGINS=bundled,apip-oidc,apip-oidc-acl` ([changelog](https://github.com/veecode-gateway/apip-plugin-oidc/blob/v1.4.0.2/CHANGELOG.md)).

Also in this release:

- Bundle smoke case for `apip-oidc-acl`.

## 0.4.0

Tested on APIP 3.10.0-veecode.12. Adds `apip-oidc`.

- `apip-plugin-oidc` added at `1.4.0.1-1`: OpenID Connect relying party and bearer-token validation, Enterprise-only in Kong. Fork of the archived `revomatico/kong-oidc`, with `ssl_verify` on by default; pins `lua-resty-openidc == 1.8.0-1` and Kong's own `lua-resty-jwt == 0.2.3-0`. Enable it with `KONG_PLUGINS=bundled,apip-oidc`. Known issue: `session_secret` does not work yet ([changelog](https://github.com/veecode-gateway/apip-plugin-oidc/blob/v1.4.0.1/CHANGELOG.md)).

Also in this release:

- Bundle smoke case for `apip-oidc`.

## 0.3.0

Tested on APIP 3.10.0-veecode.12. Renames the Kong plugins.

- `apip-plugin-mtls` `1.0.0.2-1` → `1.0.0.3-1`: the Kong plugins are now `apip-mtls-auth` and `apip-mtls-acl` (were `mtls-auth` and `mtls-acl`); enable them with `KONG_PLUGINS=bundled,apip-mtls-auth,apip-mtls-acl` ([changelog](https://github.com/veecode-gateway/apip-plugin-mtls/blob/v1.0.0.3/CHANGELOG.md)).

Also in this release:

- PDR-0002 amended: every Kong plugin we ship is named `apip-<base>`.
- The bundle smoke test fails for a plugin rock that installs a Kong plugin without the `apip-` prefix.

## 0.2.0

Tested on APIP 3.10.0-veecode.12. Adds `mtls-acl`.

- `apip-plugin-mtls` added at `1.0.0.2-1`, replacing `apip-plugin-mtls-auth` `1.0.0.1-1`: the rock is renamed and now installs `mtls-auth` and `mtls-acl` ([PDR-0007](docs/pdr/0007-coupled-plugins-share-a-repo.md)). **Security:** `mtls-acl` decides on what `mtls-auth` read from the certificate, not on a header the client can send; our earlier port of it, never in a bundle, let any client with a valid certificate pass the ACL ([changelog](https://github.com/veecode-gateway/apip-plugin-mtls/blob/v1.0.0.2/CHANGELOG.md)).
- `apip-plugin-mtls-auth` `1.0.0.1-1` is no longer in the set. It stays on luarocks.org while `0.1.1` is in use, and is withdrawn after that (PDR-0007 decision 3).

Also in this release:

- PDR-0007: coupled plugins share a repo, a rock and a version.
- The bundle smoke test runs docker-kong's install and takes the Kong plugin names from the handler modules a rock installs.

## 0.1.1

Tested on APIP 3.10.0-veecode.12. Same set as `0.1.0`; use this version instead of `0.1.0`.

- The `apip-plugins` rock no longer installs this repo's files. `0.1.0-1` installed `CHANGELOG.md`, `CLAUDE.md`, `LICENSE`, `README.md` and `ROADMAP.md` (and `0.0.0-1` all but `CLAUDE.md`) under `rocks-5.1/apip-plugins/<version>/doc/` in the APIP images, because luarocks installs matching files from the build directory as docs. The rock now builds from the empty `rock/` directory and installs only its rockspec.
- No plugin rock changed: `apip-plugin-mtls-auth` stays at `1.0.0.1-1`.

Also in this release:

- Bundle smoke test installs candidates through a real git fetch, fails if the meta-rock installs any file besides its rockspec, and compares rock lists without `diff`, which the image lacks.
- PDR-0004: exact pins with a revision, no revision bumps for the meta-rock, and when a published version may be withdrawn.

## 0.1.0

Tested on APIP 3.10.0-veecode.12. First set with a plugin; the pilot of the plugin path (ROADMAP phase 1).

- `apip-plugin-mtls-auth` added at `1.0.0.1-1`: mTLS client authentication, Enterprise-only in Kong; fixes a 500 when a certificate lacks a configured field ([changelog](https://github.com/veecode-gateway/apip-plugin-mtls-auth/blob/v1.0.0.1/CHANGELOG.md)).

Also in this release:

- Pongo adapter (`tools/pongo/`) and reusable `test-plugin.yml`: plugin specs run against `veecode/kong`.
- Bundle smoke test (`tools/smoke/`), run by `smoke.yml` and before every publish.
- PDR-0002: the handler `VERSION` stays upstream's `x.y.z`. PDR-0003: forks carry our code on `main` and track upstream as a remote.

Earlier repo setup, before 0.1.0:

- Repo set up: contract (README), meta-rockspec with an empty set, candidate roadmap.
- Reusable `publish-rock.yml` workflow publishes rocks to luarocks.org (account `veecode`) and attaches them to GitHub releases; `release.yml` runs it for this repo's tags.
- Roadmap reorganised into a migration plan: a single-plugin pilot (`mtls-auth`) validates the path before the other plugins.
- Plugin standards recorded as Plugin Decision Records (`docs/pdr/`, PDR-0001 to PDR-0006): naming and versioning, workspace and repo shape, bundle and publishing, testing with Pongo against `veecode/kong`, changelogs.
- `CLAUDE.md` for plugin sessions; plugin repos are cloned under the gitignored `plugins/`.
- README slimmed to the contract and how-to; decisions moved to the PDRs. Roadmap phase 1 reworked around the PDRs and a Pongo adapter.

## 0.0.0

- Empty set. Reserves the `apip-plugins` name on luarocks.org and is the first run of the publish workflow. Not for use by apip-parent.
