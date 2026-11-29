# PDR-0005: Plugin Testing

- **Status:** Proposed
- **Date:** 2026-11-29
- **Deciders:** VeeCode APIP team

## Context

Developing a plugin must not need an APIP build: building Kong takes long, and a plugin change does not touch Kong. Plugins still have to work on the exact Kong that APIP ships, including its pinned Lua libraries (`lua-resty-session`, `lua-resty-openssl`), which differ from upstream Kong images.

Kong's recommended workflow is [Pongo](https://github.com/Kong/kong-pongo) ([Kong docs](https://developer.konghq.com/custom-plugins/get-started/add-plugin-testing/)). It builds a test image from a Kong image plus Kong's own test files (`spec/helpers.lua`, `bin/busted`, the `Makefile` dev rocks), starts Postgres and other dependencies in Docker, and runs busted specs that use `helpers.start_kong`. It has `pongo run`, `pongo lint` (luacheck), `pongo shell` and `pongo pack`, and a GitHub Action (`Kong/kong-pongo-action`).

Pongo cannot use `veecode/kong` as is (checked against Pongo `19b7101`, 2026-10-22):

- **Version list:** its Kong OSS version list ends at 3.9.2, and it takes Kong's test files from `kong-versions/<version>/kong`, which has no 3.10.0.
- **Debian only:** its test-image Dockerfile installs build tools with `apt`; `veecode/kong` is RHEL 10.

Both are built to be overridden. `PONGO_DOCKER_FILE` selects another Dockerfile, `KONG_IMAGE` selects the base image, and a version entry is only Kong's `bin/`, `spec/` and `Makefile`, which our kong fork has at every release tag.

## Decision

1. **Plugins are tested with Pongo, against `veecode/kong`, through an APIP adapter in this repo** (`tools/pongo/`). The adapter:
   - pins Pongo to a known commit;
   - adds a Kong `3.10.0` version entry built from `veecode-gateway/kong` at the tag matching the image (`bin/`, `spec/`, `Makefile`);
   - provides a RHEL variant of Pongo's Dockerfile (`dnf` in place of `apt`), selected with `PONGO_DOCKER_FILE`;
   - runs Pongo with `KONG_IMAGE=veecode/kong:<APIP version>`, the regular image (distroless has no shell for tests).

   Developers run it from a plugin repo as a drop-in for `pongo` (for example `../../tools/pongo/apip-pongo run`). The APIP version tested is set in one place in the adapter and moves with each APIP release.
2. **Three test levels:**

   | Level | Where | What | Gate for |
   | --- | --- | --- | --- |
   | Unit and integration | Plugin repo, `spec/<name>/` | busted specs through the adapter: schema validation, handler behaviour with `helpers.start_kong`, both `postgres` and `off` (DB-less) strategies; luacheck | Every push and PR (`test.yml`), and every plugin tag |
   | Regression | Plugin repo | A spec for each security or ordering bug we fix (for example the `mtls-acl` spoofed-header case) | Same as above; never deleted |
   | Bundle smoke | This repo | Install the candidate `apip-plugins` rockspec on `veecode/kong` the way the APIP build does, start Kong with every plugin in the set enabled, send one request per plugin | Every bundle release ([PDR-0004](0004-bundle-and-publishing.md)) |

3. **APIP upgrades:** when an APIP release changes Kong or its Lua dependencies, the adapter is moved to the candidate image, and every plugin in the current set plus the bundle smoke is re-run before that APIP release ships.
4. **Until the adapter works,** plugin tests may run on plain Pongo with `KONG_VERSION=3.9.x` (official Kong image). Those results catch logic bugs but do not count as a gate for publishing a rock.

## Consequences

- The development loop is `pongo run` in a plugin repo: minutes, not an APIP build.
- Plugins are tested on the Kong and libraries users actually run.
- We maintain a small adapter, and must re-check it when Pongo changes. Pinning Pongo makes that a deliberate step.
- **Risk:** Pongo's test image builds Kong's dev rocks with `make dependencies`, which needs a C toolchain, OpenSSL headers and a Rust toolchain (`lua-reqwest`). If RHEL 10 UBI repositories lack a needed package, the adapter's Dockerfile has to install it another way. The pilot ([ROADMAP](../../ROADMAP.md)) finds out.

## Alternatives Considered

- **Test through an APIP image build.** Slow, and couples plugin work to apip-parent. Rejected.
- **Plain Pongo on upstream Kong 3.9.** No setup, but not the Kong we ship; misses library differences. Kept only as the stopgap in decision 4.
- **Our own test harness without Pongo.** Reimplements what Pongo does (test image, dependencies, `spec.helpers` wiring) and leaves Kong's documented workflow. Rejected.
- **Fork Pongo.** Heavier to keep current than an adapter on a pinned commit. Revisit if the adapter grows large.

## References

- [Kong: add plugin testing](https://developer.konghq.com/custom-plugins/get-started/add-plugin-testing/)
- [Kong PDK reference](https://developer.konghq.com/gateway/pdk/reference/)
- [Kong Pongo](https://github.com/Kong/kong-pongo)
