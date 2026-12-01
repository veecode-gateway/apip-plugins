# Roadmap

Candidate plugins and dependencies for the APIP plugin set, from a review of community plugins seen in customer images (2026-11-28). Being on this list is **not** a commitment to ship: most candidates will likely stay out. Each one records what it would take to include it.

Upstream heads below are the ones last reviewed (2026-11-28). "Ahead / behind" compares our fork's default branch with upstream's.

The current `apip-plugins` version and the rock versions in it are listed only in the [README](README.md#plugins-in-the-set). Versions named here are history: when something was fixed, published or bundled.

## Summary

| Component | Kind | Kong plugin name | Recommendation | Main blocker |
| --- | --- | --- | --- | --- |
| [`mtls-auth`](#mtls-auth) | Plugin (fork) | `apip-mtls-auth` | Included | None: in the set |
| [`mtls-acl`](#mtls-acl) | Plugin (fork) | `apip-mtls-acl` | Included | None: ACL bypass fixed in `apip-plugin-mtls` `1.0.0.2-1` |
| [`oidc`](#oidc) | Plugin (fork) | `apip-oidc` | Included | None: in the set; the plugin-only items of the [improvement plan](#oidc-improvement-plan) are done |
| [`oidc-acl`](#oidc-acl) | Plugin (fork) | `apip-oidc-acl` | Included | None: header spoofing fixed in `apip-plugin-oidc` `1.4.0.2-1` |
| [`lua-resty-openidc`](#lua-resty-openidc) | Library (upstream) | n/a | Include with `oidc` | 1.9.x blocked by Kong's dependency pins |
| [`lua-resty-jwt`](#lua-resty-jwt) | Library (Kong ships it) | n/a | Pin Kong's `0.2.3-0` | None: any other version fails the install guard |
| [`kong-spec-expose`](#kong-spec-expose) | Plugin (fork needed) | `apip-spec-expose` | Skipped | Decided 2026-11-30: no user needs it |
| [`late-file-log`](#late-file-log) | Plugin (ours) | `apip-late-file-log` | Skipped | Decided 2026-11-30: no user needs it |
| [`kong-rhsso`](#kong-rhsso) | Plugin (fork) | `apip-rhsso` | Not planned | No license |
| [`kong-oracle-idcs`](#kong-oracle-idcs) | Plugin (fork needed) | `apip-oracle-idcs` | Not planned | `ssl_verify` hard-coded off; no cache |

## Migration plan

One plugin goes through the whole path first: fork → rock on luarocks.org → `apip-plugins` set → APIP image. The other plugins wait until that pilot has shown the path works, so problems with the path are found and fixed once, on the simplest plugin.

### Phase 0: repo setup

- [x] luarocks.org account [`veecode`](https://luarocks.org/modules/veecode); its API key is the `veecode-gateway` org secret `LUAROCKS_API_KEY`.
- [x] Reusable publish workflow, [`publish-rock.yml`](.github/workflows/publish-rock.yml) ([PDR-0004](docs/pdr/0004-bundle-and-publishing.md)).
- [x] Publish `apip-plugins` `0.0.0` (empty set): reserves the name and is the workflow's first real run ([luarocks.org](https://luarocks.org/modules/veecode/apip-plugins), 2026-11-29).
- [x] Add a tag-protection ruleset in `veecode-gateway` for `v*` tags on this repo: "Immutable v* tags" blocks deletion, update and force-push of `refs/tags/v*`, with no bypass (2026-11-29).

### Phase 1: pilot with mtls-auth

**Why mtls-auth:** it is the smallest candidate, our fork is 3 ahead and 0 behind upstream, it is pure Lua with no library dependencies, and it fills a real gap (mTLS client auth is Enterprise-only in Kong). It exercises every step of the path except library pinning, which `oidc` tests in phase 2.

All of phase 1 except its last step runs in sessions started in apip-plugins ([PDR-0003](docs/pdr/0003-workspace-and-plugin-repos.md)).

#### 1a. Groundwork

- [x] Write the plugin standards as PDRs ([PDR-0001](docs/pdr/0001-plugin-decision-records.md) to [PDR-0006](docs/pdr/0006-changelogs.md)) and this repo's [CLAUDE.md](CLAUDE.md).
- [x] Trim apip-parent's [ADR-0011](https://github.com/veecode-gateway/apip-parent/blob/main/docs/adr/0011-apip-plugins-luarocks-distribution.md) to the bundle contract; the details now live in the PDRs.
- [x] Build the Pongo adapter in `tools/pongo/` ([PDR-0005](docs/pdr/0005-plugin-testing.md)): pinned Pongo, a Kong `3.10.0` version entry from our kong fork, a RHEL Dockerfile. Prove it with Kong's template plugin ([`Kong/kong-plugin`](https://github.com/Kong/kong-plugin)) on `veecode/kong:3.10.0-veecode.12` before using it on mtls-auth. Done 2026-11-29: lint clean, 8/8 specs pass (`postgres` and `off`).

#### 1b. The plugin

- [x] Transfer `kong-plugin-mtls-auth` from `veecode-platform` to `veecode-gateway` and rename it `apip-plugin-mtls-auth` ([PDR-0002](docs/pdr/0002-naming-and-versioning.md)); add the `v*` tag protection; clone it into `plugins/`. Done 2026-11-29; the org secret `LUAROCKS_API_KEY` is visible to it.
- [x] Bring the repo to the standard shape ([PDR-0003](docs/pdr/0003-workspace-and-plugin-repos.md)): `apip-plugin-mtls-auth-1.0.0.1-1.rockspec`, handler `VERSION = "1.0.0"`, `.pongo/pongorc`, `test.yml`, `release.yml`, `CHANGELOG.md`. **Finding:** Kong refuses to load a plugin whose `VERSION` has four parts, so the handler keeps upstream's `1.0.0` ([PDR-0002](docs/pdr/0002-naming-and-versioning.md) amended).
- [x] Do the mtls-auth [before-inclusion](#mtls-auth) items, with specs run through the adapter, locally and in `test.yml`. 16/16 specs pass locally (arm64) and in CI (amd64, 2m15s including the test-image build), 2026-11-29.
- [x] Tag `v1.0.0.1`: publishes `apip-plugin-mtls-auth` `1.0.0.1-1` ([luarocks.org](https://luarocks.org/modules/veecode/apip-plugin-mtls-auth), [release](https://github.com/veecode-gateway/apip-plugin-mtls-auth/releases/tag/v1.0.0.1), 2026-11-29). Installed from luarocks.org into `veecode/kong:3.10.0-veecode.12`, Kong loads it; the runtime image needs `unzip` to install rocks, which [`docker-kong/Dockerfile.plugins.rhel10`](https://github.com/veecode-gateway/docker-kong/blob/master/Dockerfile.plugins.rhel10) provides.

#### 1c. The bundle

- [x] Build the bundle smoke test ([PDR-0005](docs/pdr/0005-plugin-testing.md) level 3): [`tools/smoke/`](tools/smoke/README.md), run by `smoke.yml` and before every publish in `release.yml`. Its guards were checked against a replaced Kong rock, a missing version, a plugin without a case, and a wrong status (2026-11-29).
- [x] Release `apip-plugins` `0.1.0` with mtls-auth as the only plugin ([luarocks.org](https://luarocks.org/modules/veecode/apip-plugins), [release](https://github.com/veecode-gateway/apip-plugins/releases/tag/v0.1.0), 2026-11-29). The published version passes the bundle smoke test when installed by name from luarocks.org.

#### 1d. apip-parent (its own session, in apip-parent)

- [x] On a branch, prototype the ADR-0011 follow-ups against `0.1.0`: the docker-kong builder stage, the install guards, and the SBOM change. Build both image variants locally and run the image smoke with `KONG_PLUGINS=bundled,mtls-auth`. Done in [docker-kong#1](https://github.com/veecode-gateway/docker-kong/pull/1) and [apip-parent#3](https://github.com/veecode-gateway/apip-parent/pull/3); docker-kong `master` pins `apip-plugins` `0.1.0-1` in `apip-plugins.version`.
- [x] Update the PDRs and ADR-0011 with what the pilot taught, then ask for their approval. [ADR-0011](https://github.com/veecode-gateway/apip-parent/blob/main/docs/adr/0011-apip-plugins-luarocks-distribution.md) is Accepted (decisions 3, 4 and 6 changed); the PDRs are updated and their approval is a follow-up below.

**Exit criteria (met 2026-11-29):**

- mtls-auth's specs pass through the adapter, in CI, on the current `veecode/kong`.
- Both the regular and the distroless image, built from the single `apip-plugins` pin, load `mtls-auth`.
- The install guards pass, and fail when a rock tries to replace one Kong ships.
- The SBOM lists the plugin rock.

No APIP release ships the set before these criteria are met.

#### Follow-ups from the pilot

- [x] Add the README coverage spec of [PDR-0008](docs/pdr/0008-plugin-documentation.md) decision 4 to `apip-plugin-mtls` ([apip-plugin-mtls#3](https://github.com/veecode-gateway/apip-plugin-mtls/pull/3); `apip-plugin-oidc` has it in `spec/apip-oidc/05-readme_spec.lua`).

- [x] Stop the meta-rock from installing this repo's files: `0.0.0-1` and `0.1.0-1` install `README.md`, `ROADMAP.md`, `CHANGELOG.md`, `LICENSE` (and `CLAUDE.md` in `0.1.0-1`) as rock docs into both images. Fixed in the rockspec (`source.dir = "apip-plugins/rock"`) and guarded by the bundle smoke test.
- [x] Release `apip-plugins` `0.1.1` (same set) with that fix ([luarocks.org](https://luarocks.org/modules/veecode/apip-plugins), [release](https://github.com/veecode-gateway/apip-plugins/releases/tag/v0.1.1), 2026-11-29). A fresh install of `0.1.1-1` adds only its rockspec and `rock_manifest`.
- [x] apip-parent moves its pin in `docker-kong/apip-plugins.version` from `0.1.0-1` to `0.1.1-1` ([docker-kong#2](https://github.com/veecode-gateway/docker-kong/pull/2), [apip-parent#4](https://github.com/veecode-gateway/apip-parent/pull/4), 2026-11-30). Both images build and pass the smoke test at `0.1.1-1`.
- [x] Decide whether to withdraw `0.0.0-1` and `0.1.0-1` from luarocks.org ([PDR-0004](docs/pdr/0004-bundle-and-publishing.md) decision 8): both deleted 2026-11-29, before the pin moved, so APIP image builds fail until it does.
- [x] PDR-0004: exact pins with a revision; no revision bumps for the meta-rock; when a published version may be withdrawn.
- [x] Bundle smoke guards compare without `diff` (the image has none), and install candidates through a real git fetch.
- [x] Approve the six PDRs: all Accepted 2026-11-29; PDR-0005's stopgap decision (plain Pongo on Kong 3.9) removed.

### Phase 2: remaining plugins

Starts only after the pilot. Each plugin follows the same path, in this order:

1. [`mtls-acl`](#mtls-acl): fix the priority bug first. It is coupled to `mtls-auth`, so under [PDR-0007](docs/pdr/0007-coupled-plugins-share-a-repo.md) it joins that repo, renamed `apip-plugin-mtls`. Done 2026-11-30, in `apip-plugins` `0.2.0`; the old `apip-plugin-mtls-auth` rock was withdrawn the same day.
2. [`oidc`](#oidc), with its [libraries](#libraries-referenced-not-forked): the first plugin to pin libraries. In `apip-plugins` `0.4.0` (2026-11-30); flow tests against a fake OpenID provider added in [apip-plugin-oidc#3](https://github.com/veecode-gateway/apip-plugin-oidc/pull/3).
3. [`oidc-acl`](#oidc-acl): depends on the `oidc` patch, and under PDR-0007 lives in `apip-plugin-oidc` with it. In `apip-plugins` `0.5.0` (2026-11-30).
4. ~~The optional ones, [`kong-spec-expose`](#kong-spec-expose) and [`late-file-log`](#late-file-log)~~: skipped (2026-11-30). Their sections below stay as the record of what including them would take.

After phase 2, `oidc` work continues in the [oidc improvement plan](#oidc-improvement-plan).

### Licenses and notices

Requested 2026-12-01. The bundle redistributes third-party code in a public image, so it should credit it as a regular open-source project does. Today `apip-plugin-mtls` and `apip-plugin-oidc` each have a `LICENSE` and a `NOTICE`, but this repo has no list of what the set contains and under which licenses, and nothing checks that a new plugin or library brings a license we can redistribute.

- [x] Audit every component the bundle installs: each plugin repo and its upstream, and each library it pins (today `lua-resty-openidc` and `lua-resty-jwt`). For each, record the SPDX license, the license file at the pinned tag or commit, the copyright holders, and any upstream `NOTICE` file that Apache-2.0 section 4(d) requires us to keep. Done 2026-12-01, for `apip-plugins` `1.0.1`:
  - Everything the bundle installs is Apache-2.0: both plugin repos, their four upstreams, and `lua-resty-openidc`.
  - None of the four plugin upstreams nor `lua-resty-openidc` has a `NOTICE` file, so section 4(d) asks nothing of us for them.
  - `lua-resty-jwt` `0.2.3-0` has a `NOTICE`, and it vendors `lua-resty-hmac` (BSD-2-Clause, stated only in its README). Kong installs both, not the bundle, so carrying their notices is Kong's job (apip-parent).
- [x] Check each plugin repo keeps upstream's license and notice: the original `LICENSE` unchanged, upstream's `NOTICE` text carried into ours, our changes stated as Apache-2.0 section 4(b) asks, and the rockspec `license` field matching. Done 2026-12-01: both repos pass.
  - Each `LICENSE` is identical to its upstream's. `apip-plugin-oidc` has the one from `kong-oidc`; `kong-plugin-oidc-acl`'s differs only in its filled-in copyright line, which our `NOTICE` and README carry.
  - Each repo has a `NOTICE` naming the upstream copyright holders and VeeCode. Each states its changes in `CHANGELOG.md` and the README, and its rockspec says `Apache-2.0`.
- [x] Add a `NOTICE` (or `THIRD-PARTY-NOTICES.md`) to this repo listing each component in the current bundle, with its version, license, copyright and source link. Update it in the same PR that changes the set, as the README's plugin table is. Done: [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md).
- [x] Decide how the notices reach the image. Decided 2026-12-01: apip-parent keeps one unified `NOTICE` for the whole APIP image (Kong, its libraries and the plugin set), and docker-kong ships it. [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md) stays here as the plugin input: apip-parent copies the list of the bundle version it pins each time it moves the pin. The plugin rocks stay as they are.
  - [ ] apip-parent: write the unified `NOTICE` and ship it in both images (apip-parent work, its own session).
  - **Finding (from luarocks' source, not yet checked in an image):** a rock with no `build.copy_directories` installs, as docs, only files whose names start with `readme`, `license` or `copying`, or end in `.md` (`src/luarocks/build.lua`, `install_default_docs`). Each plugin rock therefore installs `README.md`, `CHANGELOG.md` and `LICENSE`, but not `NOTICE` (nor `apip-plugin-oidc`'s `AUTHORS`). The copyright lines still reach the image in each README's License section. `lua-resty-openidc` installs its `LICENSE.txt`.
- [ ] Record the rule in a PDR: which licenses a plugin or library may have (for example Apache-2.0, MIT, BSD), what it must ship, and that a component with no license is not included (as `kong-rhsso`).
- [ ] Add a check to the bundle smoke test or CI that fails when a component in the set is missing from the notice file.

## Research

Ideas being studied, not planned for the bundle.

- **Circuit breaker** (2026-12-01): a plugin that fails fast while an API keeps failing. Forking `dream11/kong-circuit-breaker` was rejected because it adds too little. Findings and open questions are in [docs/research/circuit-breaker.md](docs/research/circuit-breaker.md).

The per-plugin sections below use upstream's plugin names; ours are `apip-<base>` (summary table, [PDR-0002](docs/pdr/0002-naming-and-versioning.md)). The repo and rock names in the per-plugin checklists below predate PDR-0007: `mtls-acl` ships in `apip-plugin-mtls` and `oidc-acl` in `apip-plugin-oidc`, with no rock of their own.

Transfer each fork from `veecode-platform` (`kong-plugin-mtls-acl`, `kong-plugin-oidc-acl`, `kong-plugin-late-file-log`) when its turn comes, renamed to `apip-plugin-<name>`; new forks (`oidc`, `kong-spec-expose`) are created with that name (`oidc` done 2026-11-30). `kong-rhsso` stays where it is (not planned).

## Plugins

### mtls-auth

Authenticates clients by their TLS client certificate and forwards certificate details (PEM, fingerprint, serial, subject/issuer DN, CN, O) to the upstream as headers. Kong OSS has no equivalent (it is Enterprise-only).

| | |
| --- | --- |
| Upstream | `callistaenterprise/kong-plugin-mtls-auth` @ `7007140b50ee` (2023-04-14), no tags, quiet since 2023 |
| Our fork | `veecode-gateway/apip-plugin-mtls` (2026-11-30), shared with `mtls-acl`; was `apip-plugin-mtls-auth`, moved from `veecode-platform/kong-plugin-mtls-auth` |
| Published rock | `apip-plugin-mtls`, version in the [README](README.md#plugins-in-the-set) (before: `apip-plugin-mtls-auth` `1.0.0.1-1`, withdrawn 2026-11-30) |
| License | Apache-2.0 |

**Our patches:** ported to the Kong 3.x plugin API (upstream uses `BasePlugin`, removed in Kong 3.0, so upstream does not load on 3.x); priority changed from 975 to 1601.

**Known issues:** dead commented-out code. Needs Kong's client-certificate verification enabled through nginx directives (`ssl_verify_client` and a CA), which must be documented.

**Before inclusion:**

- [x] Re-check the priority together with `mtls-acl` (see below): 1601 stays (after `cors` 2000 and `session` 1900, before `jwt` 1450 and every other bundled auth plugin); `mtls-acl` must go below it.
- [x] Remove dead code; add tests (valid cert, missing cert, invalid cert, headers set). The tests found a 500 when a certificate lacks a configured field (e.g. no `O`); fixed by removing the header.
- [x] Document the nginx/Kong settings needed for client-certificate verification (README: `optional` vs `on`, measured behaviour).
- [x] Rename the rock to `apip-plugin-mtls-auth`; publish `1.0.0.1-1` (tag `v1.0.0.1`).

### mtls-acl

Allows or denies requests by a certificate attribute (typically the CN) that `mtls-auth` passes along in a header.

| | |
| --- | --- |
| Upstream | `callistaenterprise/kong-plugin-mtls-acl` @ `c2ce6a13bf48` (2023-04-14), no tags, quiet since 2023 |
| Our fork | `veecode-gateway/apip-plugin-mtls`, shared with `mtls-auth`; history merged from `veecode-platform/kong-plugin-mtls-acl` @ `5ca6c6a6c84b` (2024-02-23) |
| Published rock | `apip-plugin-mtls`, version in the [README](README.md#plugins-in-the-set) |
| License | Apache-2.0 |

**Our patches:** same Kong 3.x port; reads the certificate value from `kong.ctx.shared`, where `mtls-auth` puts it; priority 950, as upstream.

**Known issues (fixed in `1.0.0.2`):**

- **ACL bypass (confirmed by a spec, 2026-11-30).** Kong runs higher priorities first, so `mtls-acl` (1602) runs before `mtls-auth` (1601) and reads the CN header as the client sent it, before `mtls-auth` overwrites it. A client with a valid certificate that is not allowed sends an allowed value and gets a 200; an allowed client that sends no header gets a 403, so the pair never worked as configured. Upstream's order (auth 975, then ACL 950) was correct.
- A leftover `MtlsAcl:new` calls `super`, which no longer exists (never called, but dead).

**Before inclusion:**

42/42 specs pass locally (arm64) and in CI (amd64), on `postgres` and `off` (2026-11-30).

- [x] Write a regression test that sends a spoofed CN header with a valid, non-allowed certificate (`spec/mtls/10-acl_spec.lua`, both plugins on one route).
- [x] Set the priority below `mtls-auth`; remove dead code. Back to upstream's 950.
- [x] Read the certificate data from `kong.ctx.shared` instead of a request header: `mtls-auth` records each header it sets in `kong.ctx.shared.mtls_auth_headers`, and `mtls-acl` looks up `certificate_header_name` there. No schema change; it answers 403 when `mtls-auth` did not set that header on the request.
- [x] Rename the `apip-plugin-mtls-auth` repo and rock to `apip-plugin-mtls`, add `mtls-acl` to it, and publish `1.0.0.2-1` (tag `v1.0.0.2`): [luarocks.org](https://luarocks.org/modules/veecode/apip-plugin-mtls), [release](https://github.com/veecode-gateway/apip-plugin-mtls/releases/tag/v1.0.0.2), 2026-11-30.
- [x] Release `apip-plugins` `0.2.0` with `apip-plugin-mtls` `1.0.0.2-1` (2026-11-30).
- [x] Rename the Kong plugins to `apip-mtls-auth` and `apip-mtls-acl` ([PDR-0002](docs/pdr/0002-naming-and-versioning.md), amended 2026-11-30) and publish `apip-plugin-mtls` `1.0.0.3-1` (tag `v1.0.0.3`): [luarocks.org](https://luarocks.org/modules/veecode/apip-plugin-mtls), [release](https://github.com/veecode-gateway/apip-plugin-mtls/releases/tag/v1.0.0.3), 2026-11-30.
- [x] Release `apip-plugins` `0.3.0` with `apip-plugin-mtls` `1.0.0.3-1`; rename the smoke cases to `apip-mtls-auth.json` and `apip-mtls-acl.json` (2026-11-30).
- [x] apip-parent moves its pin in `docker-kong/apip-plugins.version` from `0.1.1-1` to `0.3.0-1`, skipping `0.2.0`, so no APIP release ships the old plugin names ([docker-kong#3](https://github.com/veecode-gateway/docker-kong/pull/3), [apip-parent#7](https://github.com/veecode-gateway/apip-parent/pull/7), 2026-11-30).
- [x] Withdraw the orphaned `apip-plugin-mtls-auth` `1.0.0.1-1` from luarocks.org once no bundle version in use pins it: deleted by hand 2026-11-30, after the pin above moved and before any APIP release shipped `0.1.1`; recorded in `CHANGELOG.md`. `apip-plugins` `0.1.1-1` no longer installs.

### oidc

OpenID Connect relying party and bearer-token validation (JWT or introspection), on top of `lua-resty-openidc`. The most widely used community OIDC plugin for Kong OSS.

| | |
| --- | --- |
| Upstream | `revomatico/kong-oidc` @ `1b67d1ac1860` (2024-04-12), tag `v1.4.0-1`, **archived** (its origin, `nokia/kong-oidc`, is archived too) |
| Our fork | `veecode-gateway/apip-plugin-oidc` (2026-11-30); `oidc-acl` joins it later ([PDR-0007](docs/pdr/0007-coupled-plugins-share-a-repo.md)) |
| Published rock | `apip-plugin-oidc`, version in the [README](README.md#plugins-in-the-set) |
| License | Apache-2.0 |

**Known issues:**

- Rockspec pins `lua-resty-openidc ~> 1.7.6-3`. The published 1.7.6-3 needs `lua-resty-session <= 3.10`, which Kong 3.10 (4.0.5) can't satisfy; that is why images used a personal branch with session 4.x support. Upstream merged that work in 1.8.0.
- `ssl_verify` defaults to `"no"`.
- Defines global functions (`handle`, `make_oidc`, …).
- With archived upstreams, we become the maintainers; consider watching active forks for fixes.

**Before inclusion:**

- [x] Fork into `veecode-gateway` as `apip-plugin-oidc` (2026-11-30): default branch `main`, `v*` tag protection, upstream remote `upstream-oidc`; cloned into `plugins/`. The org secret `LUAROCKS_API_KEY` is visible to every repo in the org.
- [x] Pin `lua-resty-openidc == 1.8.0-1` and `lua-resty-jwt == 0.2.3-0` (the version Kong ships, see [lua-resty-jwt](#lua-resty-jwt)) in the rockspec; flip the `ssl_verify` default to verify; make the globals local. Plugin renamed `apip-oidc`, repo in the standard shape ([apip-plugin-oidc#1](https://github.com/veecode-gateway/apip-plugin-oidc/pull/1), 2026-11-30).
- [x] Run the existing test suite on the APIP image: upstream's luaunit tests ported to busted, plus schema specs and a Kong-level spec; 44/44 pass locally (arm64) and in CI (amd64), on `postgres` and `off`.
- [x] Add tests for the flows we document, against a fake OpenID provider ([mock-oauth2-server](https://github.com/navikt/mock-oauth2-server) as a Pongo dependency): the authorization code flow, bearer JWT via JWKS, introspection ([apip-plugin-oidc#3](https://github.com/veecode-gateway/apip-plugin-oidc/pull/3)).
- [x] Fix `session_secret`: the plugin wrote `ngx.var.session_secret`, which Kong does not define, so every request with it failed with a 500; it now goes to `lua-resty-session` ([apip-plugin-oidc#3](https://github.com/veecode-gateway/apip-plugin-oidc/pull/3)); shipped in `apip-plugin-oidc` `1.4.0.3-1` and `apip-plugins` `0.6.0` (2026-11-30).
- [x] Rename the rock to `apip-plugin-oidc`; publish `1.4.0.1-1` (tag `v1.4.0.1`): [luarocks.org](https://luarocks.org/modules/veecode/apip-plugin-oidc), [release](https://github.com/veecode-gateway/apip-plugin-oidc/releases/tag/v1.4.0.1), 2026-11-30.
- [x] Release `apip-plugins` `0.4.0` with `apip-plugin-oidc` `1.4.0.1-1`, and the `apip-oidc.json` smoke case (2026-11-30).
- [ ] apip-parent moves its pin in `docker-kong/apip-plugins.version` to the current bundle in the [README](README.md#plugins-in-the-set) (apip-parent work, its own session).

### oidc improvement plan

Written 2026-11-30, after `apip-plugin-oidc` `1.4.0.3` (in `apip-plugins` `0.6.0`). Items 1 and 2 shipped in `1.4.0.4` (`apip-plugins` `0.7.0`). On 2026-12-01 the plugin-only parts of items 3 and 5 to 9 were merged: `1.4.0.5` (hardening) and `1.4.0.6` (breaking schema, caching, consumers, session storage). Both are published, and `apip-plugins` `1.0.0` ships `1.4.0.6`. Each item says where the change lives. A change to the kong fork or to docker-kong is apip-parent work: it needs an apip-parent ADR (and, for a core patch, an entry in its UPSTREAM-SYNC conflict table, [ADR-0005](https://github.com/veecode-gateway/apip-parent/blob/main/docs/adr/0005-plugins-first-extension-policy.md)), and is proposed there, not done from here.

**Why now:** no APIP release ships `apip-oidc` yet; docker-kong still pins `apip-plugins` `0.3.0-1`. Until apip-parent moves that pin, a breaking change to the plugin's configuration costs nobody a migration. Items 1 to 4 should land before the pin moves, and apip-parent should pin a bundle that has them: `1.0.0` or later, the first with `1.4.0.6` (a major bundle version, since the plugin's configuration changes incompatibly, [PDR-0002](docs/pdr/0002-naming-and-versioning.md)).

#### Before apip-parent ships the plugin

- **1. Clear identity headers the client sent.** Done in `1.4.0.4` ([apip-plugin-oidc#4](https://github.com/veecode-gateway/apip-plugin-oidc/pull/4)), following RFC 9700 section 4.13; `Authorization` is kept. `apip-oidc` never clears `X-Userinfo`, `X-Access-Token` or `X-ID-Token` from the incoming request: on a path in `filters`, with `skip_already_auth_requests`, or with a `disable_*_header` option, the upstream receives whatever the client put there. Clear them at the start of `access` on every request the plugin sees, as `injectHeaders` already does for `header_names`. Security; plugin only; add a provider spec per case.
- **2. A safe default for `session_secret`.** Done in `1.4.0.4` ([apip-plugin-oidc#4](https://github.com/veecode-gateway/apip-plugin-oidc/pull/4)): a random default as in Kong's `session` plugin; verified with 4 workers in postgres and DB-less mode. Several DB-less nodes serving the same logins still need an explicit secret. Without it, each nginx worker uses its own random key (measured: [apip-plugin-oidc#3](https://github.com/veecode-gateway/apip-plugin-oidc/pull/3)), so the authorization code flow breaks with more than one worker, and Kong's default is one worker per CPU. Follow Kong's own `session` plugin: a random secret generated when the plugin is configured and stored with it. Plugin only; check it in DB-less mode, where defaults are applied when the declarative config is loaded.
- **3. Modernize the schema in one breaking release.** Done in `1.4.0.6` ([apip-plugin-oidc#7](https://github.com/veecode-gateway/apip-plugin-oidc/pull/7)), with `response_type` removed rather than enumerated (openidc 1.8.0 always uses `code`), and `redirect_uri` required whenever the plugin can start a login.
  - Booleans for the 13 `"yes"`/`"no"` string flags.
  - `one_of` for the enumerated strings (`unauth_action`, `token_endpoint_auth_method`, `introspection_endpoint_auth_method`, `response_type`).
  - `referenceable = true` on `client_secret` and `session_secret`, so they can come from a Kong vault (`{vault://env/...}`).
  - No made-up default for `discovery` (today `https://.well-known/openid-configuration`).
  - An explicit callback path instead of upstream's redirect URI, which is the request path with its trailing slash toggled.
  - `introspection_cache_ttl` (0 = off) in place of `introspection_cache_ignore`, which openidc reads as true whatever its value ([research](docs/research/oidc-caching.md), item 5).
   Plugin only; one CHANGELOG entry listing every renamed or retyped field.
- **4. Release and bundle**, then tell apip-parent which bundle version to pin. Done 2026-12-01: `1.4.0.5-1` and `1.4.0.6-1` published, `apip-plugins` `1.0.0` pins `1.4.0.6-1`. apip-parent should move its docker-kong pin to the current bundle in the [README](README.md#plugins-in-the-set).

#### Performance

- **5. Cache discovery, JWKS and introspection.** `lua-resty-openidc` caches only in nginx shared dicts named `discovery`, `jwks`, `introspection` and `jwt_verification`. Kong's template defines none of them, so the plugin fetches the discovery document (and, for JWTs, the JWKS) from the provider on every request it handles. Measure it first with a provider spec. Then, in order of preference:
  - plugin: fetch and cache the discovery document with `kong.cache` and pass it to `lua-resty-openidc` as a table, which it accepts (covers discovery only);
  - docker-kong: declare the four dicts through Kong's nginx directive injection (`nginx_http_*`), if it can declare several `lua_shared_dict`s (to verify), or an `nginx_http_include` file shipped in the image (apip-parent ADR, no core patch);
  - kong fork: four `lua_shared_dict` lines in `kong/templates/nginx_kong.lua` (a core patch; small, but the template changes upstream from time to time).
  - **Decided 2026-11-30** ([research](docs/research/oidc-caching.md)): plugin only, in `kong.cache`; none of the nginx or kong fork options above.
    - Ship the hardening first: pass `jwt_verification_cache_ignore = true`. On 1.8.0 that cache lets a token through routes with another audience or provider (measured).
    - Then cache discovery (3600 s) and JWKS keys by `kid` (3600 s), with unknown-`kid` refetches limited to one per 30 s.
    - Introspection caching stays opt-in (`introspection_cache_ttl`, 60 s suggested), and its fix joins item 3.
  - **Done:** the hardening in `1.4.0.5` ([apip-plugin-oidc#6](https://github.com/veecode-gateway/apip-plugin-oidc/pull/6)); the caches in `1.4.0.6` ([#7](https://github.com/veecode-gateway/apip-plugin-oidc/pull/7)). Measured with 4 workers, 20 requests: bearer JWT 1 discovery and 1 JWKS fetch (was 20 and 20), cached introspection 1 call, and no JWKS fetch for unknown key ids within the interval, even while the fetch fails. While the provider is unreachable, kong.cache keeps serving expired entries 30 s at a time (`db_resurrect_ttl`).

#### lua-resty-openidc 1.9.x

- **6. Get the 1.9.x security fixes** (unsupported ID-token audience types, the shared JWT-verification cache with extra claim validators, DPoP nonces, stricter introspection `active` handling). `lua-resty-openidc` 1.9.4 needs `lua-resty-openssl >= 1.8.0`, `lua-resty-session == 4.3.0-1` and `lua-resty-jwt >= 0.4.0`. Kong 3.10 ships openssl 1.5.1, session 4.0.5 and jwt 0.2.3, and upstream Kong `master` still pins the same versions (checked 2026-11-30). The jwt bump is the hard one: `lua-resty-gcp` 0.0.13 pins `lua-resty-jwt == 0.2.3`, and newer `lua-resty-gcp` releases switch to `kong-lua-resty-jwt` 0.3.0, which installs the same `resty.jwt` module and is still older than 0.4.0.
  - **Now (plugin only):** review each 1.9.x fix against the flows `apip-oidc` uses, and mitigate in the plugin where one applies (for example, the plugin already builds its own claim spec for bearer JWTs). **Done** in `1.4.0.5` ([apip-plugin-oidc#6](https://github.com/veecode-gateway/apip-plugin-oidc/pull/6)): the `jwt_verification` cache is never used, introspection answers need a boolean `active = true`, and ID tokens whose `aud` is neither a string nor a list get 401. DPoP does not exist in 1.8.0; the logout and revocation-store fixes concern 1.9.x's session handling.
  - **Later (kong fork, apip-parent ADR):** bump `lua-resty-openssl` and `lua-resty-session` in `kong-latest.rockspec`, and move to `lua-resty-jwt` 0.4.0 with `lua-resty-gcp`'s pin relaxed. The diff is a few rockspec lines, so tracking upstream stays easy: they only conflict when upstream touches the same pins, and once upstream bumps past them, our change is dropped. It needs Kong's own test suite for the users of those libraries (`session` plugin, ACME, AWS and GCP vaults), and the plugin then pins `lua-resty-openidc` 1.9.x.

#### Features

- **7. Map the token to a Kong consumer** (by `sub` or a configured claim), so per-consumer plugins such as rate limiting work on OIDC users. Document that Kong's bundled `acl` plugin already works with the groups `apip-oidc` puts in `kong.ctx.shared.authenticated_groups`. Plugin only. **Done** in `1.4.0.6` ([apip-plugin-oidc#8](https://github.com/veecode-gateway/apip-plugin-oidc/pull/8)): `consumer_claim`, `consumer_by`, `consumer_optional`.
- **8. Session storage options** (`lua-resty-session`'s shared memory or Redis storage) for providers whose tokens make the cookie too large. Plugin only. **Done** in `1.4.0.6` ([apip-plugin-oidc#9](https://github.com/veecode-gateway/apip-plugin-oidc/pull/9)): `session_storage` `cookie`, `shm` or `redis`.
- **9. Provider specs for logout and token refresh** (`end_session_endpoint`, `refresh_token`), which mock-oauth2-server supports. Plugin only. **Done** with item 8: logout revokes server-side sessions, and an expired access token is renewed. The plugin's default `redirect_after_logout_uri` (`/`) means logout never reaches the provider's `end_session_endpoint` unless an operator clears it; left as upstream behaves.

### oidc-acl

Allows or denies requests by the user's roles. Upstream read them from the userinfo header the `oidc` plugin sets; ours reads the claims `apip-oidc` authenticated.

| | |
| --- | --- |
| Upstream | `pravin-raha/kong-plugin-oidc-acl` @ `115a8681b6b1` (2024-04-07), tag `v1.0-5`, quiet since 2024 |
| Our fork | `veecode-gateway/apip-plugin-oidc`, shared with `oidc`; upstream `v1.0-5` history merged in (it includes the only change in `veecode-platform/kong-plugin-oidc-acl` @ `8b1cab805252`) |
| Published rock | `apip-plugin-oidc` (shared with `apip-oidc`, PDR-0007), version in the [README](README.md#plugins-in-the-set) |
| License | Apache-2.0 |

**Known issues (fixed in `1.4.0.2`):**

- Reads roles from the `X-Userinfo` request header. That is only safe when `oidc` runs on the same request and always overwrites it; with `oidc` filters or `disable_userinfo_header`, a client-supplied header reaches the ACL and roles can be spoofed.
- Returns a 500 when the token has no `realm_access.roles` (a Keycloak-specific claim).
- Accepts `blacklist` but never reads it, so a blacklist-only configuration returns a 500.
- Defines three global functions.

**Before inclusion:**

78/78 specs pass locally (arm64) and in CI (amd64), on `postgres` and `off` (2026-11-30).

- [x] Resync to upstream `v1.0-5`: merged into `apip-plugin-oidc` as unrelated history, under PDR-0007.
- [x] Rewrite: local functions, nil-safe role lookup, configurable `roles_claim` (dotted path, default `realm_access.roles`), a working `blacklist`, and roles read from `kong.ctx.shared.apip_oidc_userinfo`, which `apip-oidc` now sets; a request `apip-oidc` did not authenticate gets 403.
- [x] Add tests, including spoofed-header cases: `spec/oidc/10-acl_spec.lua` runs both plugins in Kong against a stub introspection endpoint.
- [x] Ship it in `apip-plugin-oidc` (PDR-0007), not a rock of its own: `1.4.0.2-1` (tag `v1.4.0.2`), [release](https://github.com/veecode-gateway/apip-plugin-oidc/releases/tag/v1.4.0.2), 2026-11-30 ([apip-plugin-oidc#2](https://github.com/veecode-gateway/apip-plugin-oidc/pull/2)).
- [x] Release `apip-plugins` `0.5.0` with `apip-plugin-oidc` `1.4.0.2-1`, and the `apip-oidc-acl.json` smoke case (2026-11-30).
- [ ] apip-parent moves its pin in `docker-kong/apip-plugins.version` to the current bundle in the [README](README.md#plugins-in-the-set) (apip-parent work, its own session).

### kong-spec-expose

**Skipped (2026-11-30).** Kept as a record; revisit only if a user needs it.

Serves the upstream API's OpenAPI spec from a configured URL on `GET …/specz`.

| | |
| --- | --- |
| Upstream | `Optum/kong-spec-expose` @ `0dba2d1fc315` (2021-08-04), no tags (rock `1.2-1`), stale |
| Our fork | none yet |
| License | Apache-2.0 |

**Known issues:** `ssl_verify = false` is hard-coded for the spec fetch; any `GET` whose path ends in `/specz` is intercepted, even if the upstream API has such a path.

**Before inclusion:**

- [ ] Fork; make `ssl_verify` configurable (default on) and the trigger path configurable.
- [ ] Add tests; rename the rock to `apip-plugin-kong-spec-expose`; publish `1.2.0.1-1` (tag `v1.2.0.1`).

### late-file-log

**Skipped (2026-11-30).** Kept as a record; revisit only if a user needs it.

A copy of Kong's core `file-log` plugin with a different priority (1800 instead of 9), so it logs at a different point in the log phase.

| | |
| --- | --- |
| Upstream | none; derived from Kong core `kong/plugins/file-log/` |
| Our repo | `veecode-platform/kong-plugin-late-file-log` @ `c802393785e4` (2024-02-27), not a fork |
| License | Apache-2.0 |

**Known issues:** no rockspec (cannot be installed by the build as is); drifts from core `file-log` with every upstream Kong change.

**Before inclusion:**

- [ ] Confirm the use case still needs a separate plugin.
- [ ] Add a rockspec; diff against the core `file-log` of the target Kong version and port fixes.
- [ ] Add a check that flags core `file-log` changes on each APIP upstream sync.
- [ ] Publish `apip-plugin-late-file-log` `1.0.0.1-1` (tag `v1.0.0.1`).

### kong-rhsso

Validates bearer tokens against Red Hat SSO / Keycloak token introspection, with optional caching.

| | |
| --- | --- |
| Upstream | `pedrofarbo/kong-rhsso` @ `45675418ce05` (2025-09-10), no tags |
| Our fork | `veecode-platform/kong-rhsso` @ `c7ac19b42c11` (2025-03-19) |
| Published rock | `kong-plugin-kong-rhsso` up to `0.2.0-1` (by upstream) |
| Ahead / behind | 0 / 3 (upstream merged our PR #3, then moved on) |
| License | **none** |

**Known issues:**

- **No license file**, upstream or in our fork: it cannot be redistributed in a public image.
- `ssl_verify` defaults to false.
- Cache TTL (default 300s) is not capped at the token's `exp`, so a revoked token keeps working until the cache expires.
- Stores its cache in Kong's internal `kong` shared dict.
- Overlaps with `oidc` introspection.

**Why not planned:** licensing, and `oidc` covers the same need. Revisit only if the author adds a license and a customer needs behavior `oidc` lacks.

### kong-oracle-idcs

Validates bearer tokens against Oracle IDCS token introspection, trying several configured clients in turn.

| | |
| --- | --- |
| Upstream | `pedrofarbo/kong-oracle-idcs` @ `cf516182635b` (2025-09-10), no tags |
| Our fork | none |
| Published rock | `kong-plugin-oracle-idcs` up to `0.2.2-1` (by upstream) |
| License | MIT |

**Known issues:**

- `ssl_verify = false` is hard-coded: a network attacker can read the client secrets sent on every introspection call and forge an `active: true` answer.
- No cache: one introspection call per request, per configured client.
- `active` is checked for truthiness, so a string `"false"` passes.
- Logs the introspection response body at debug level.
- Overlaps with `oidc` introspection.

**Why not planned:** the security defects need a rewrite, and `oidc` covers the same need. Revisit if a customer needs it.

## Libraries (referenced, not forked)

Pinned with `==` in the rockspecs of the plugins that need them, from their published rocks on luarocks.org.

### lua-resty-openidc

The OIDC library behind the `oidc` plugin.

| | |
| --- | --- |
| Upstream | `zmartzone/lua-resty-openidc` @ `651f73890e7c` (2026-11-29), latest tag `v1.9.4`, active |
| Published rocks | up to `1.9.4-1` on luarocks.org (2026-11-30) |
| Target pin | `lua-resty-openidc == 1.8.0-1`, in the `apip-plugin-oidc` rockspec |
| License | Apache-2.0 |

**Install check (2026-11-30):** with `lua-resty-jwt == 0.2.3-0`, `1.8.0-1` passes docker-kong's install guard on `veecode/kong:3.10.0-veecode.12`. It adds one rock and one file (`resty/openidc.lua`, no clash). Its other dependencies are met by the rocks Kong ships (`lua-resty-http` 0.17.2, `lua-resty-session` 4.0.5, `lua-resty-jwt` 0.2.3-0), and `require "resty.openidc"` loads under `resty`.

**Why 1.8.0:** it is the first release with `lua-resty-session` 4.x support, and the newest one that works with Kong 3.10's pinned dependencies (`lua-resty-session` 4.0.5, `lua-resty-openssl` 1.5.1, `lua-resty-http` 0.17.2). 1.9.0 needs `lua-resty-openssl >= 1.8.0`; 1.9.1+ needs `lua-resty-session == 4.2.0-1`; 1.9.4 needs `lua-resty-session == 4.3.0-1` and `lua-resty-jwt >= 0.4.0`.

**Missing from 1.8.0 (security fixes in 1.9.x):** rejection of unsupported ID-token audience claim types; no shared JWT-verification cache when extra claim validators are passed; DPoP nonces scoped per request; stricter introspection `active` handling.

**Follow-up:**

- [ ] Ask for an APIP release plan item to bump Kong's `lua-resty-openssl` and `lua-resty-session` pins, then move to 1.9.x.
- [x] Until then, review each 1.9.x fix for exposure through the `oidc` plugin's flows: mitigated in `apip-plugin-oidc` `1.4.0.5` (ROADMAP item 6, "Now").

### lua-resty-jwt

JWT signing and verification, required by `lua-resty-openidc` (`>= 0.2.0`). **Kong ships it:** `lua-resty-jwt` `0.2.3-0` is in the APIP image as a dependency of `lua-resty-gcp` `0.0.13`, which is why Kong's rockspec does not list it.

| | |
| --- | --- |
| Upstream | `cdbattags/lua-resty-jwt` @ `28775d72c9d6` (2026-10-07), latest tag `v0.4.0`, active |
| Published rocks | up to `0.4.0-1` on luarocks.org |
| In the APIP image | `0.2.3-0`, through `lua-resty-gcp` `0.0.13` (`veecode/kong:3.10.0-veecode.12`) |
| Target pin | `lua-resty-jwt == 0.2.3-0`, in the `apip-plugin-oidc` rockspec |
| License | Apache-2.0 |

**Why 0.2.3-0 (checked 2026-11-30, with docker-kong's install guard on `veecode/kong:3.10.0-veecode.12`):**

- Any other version adds a second `lua-resty-jwt` next to Kong's ([PDR-0004](docs/pdr/0004-bundle-and-publishing.md) decision 2). With `0.4.0-1` luarocks installs both, refuses to remove `0.2.3-0` because `lua-resty-gcp` needs it, and the guard fails. Pinning `0.2.3-0` installs nothing.
- `lua-resty-openidc` 1.8.0 calls only `sign`, `load_jwt`, `verify_jwt_obj` and `jwt-validators.set_system_leeway`, which `0.2.3-0` has. Under `resty`, HS256 and RS256 tokens sign and verify with it, and a wrong key is rejected.
- No module clash: `resty.jwt`, `resty.jwt-validators`, `resty.evp` and `resty.hmac` are already in the image as Kong's own rock.
- The pin moves only when Kong moves `lua-resty-gcp` to a version that depends on another `lua-resty-jwt`. Re-check it on each APIP upstream sync.

**Notes from the check:**

- Every published `.src.rock` checked (`0.2.3-0`, `0.2.4-1`, `0.3.2-1`, `0.4.0-1`) bundles the `third-party/lua-resty-hmac` submodule, so luarocks does not need git to get it.
- `0.2.4-1` to `0.3.2-1` name no `source.tag`: building one from its rockspec takes the default branch's head, not a release (the `.src.rock` is a snapshot from publish time).
- `0.3.2-1` adds `resty.utils`, and `0.4.0-1` also adds `resty.jwt-zlib` and `resty.jwt.jwk`; none of them is in the image today.
