# PDR-0005: Plugin Testing

- **Status:** Accepted (2026-11-29)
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
   | Unit and integration | Plugin repo, `spec/apip-<base>/` | busted specs through the adapter: schema validation, handler behaviour with `helpers.start_kong`, both `postgres` and `off` (DB-less) strategies; luacheck | Every push and PR (`test.yml`), and every plugin tag |
   | Regression | Plugin repo | A spec for each security or ordering bug we fix (for example the `apip-mtls-acl` spoofed-header case) | Same as above; never deleted |
   | Bundle smoke | This repo | Build both APIP images (regular and distroless) with the candidate `apip-plugins` rockspec, using docker-kong's own Dockerfiles and install script; start Kong with every plugin in the set enabled and configured; send one request per plugin | Every bundle release ([PDR-0004](0004-bundle-and-publishing.md)) |

3. **Who runs Kong, and for what** (added 2026-11-30). Three places start a Kong with plugins, and each answers one question:

   | Where | Question | Knows |
   | --- | --- | --- |
   | Plugin repo (Pongo) | Does this plugin behave? | The plugin's configuration and behaviour |
   | This repo (bundle smoke) | Does the set install, load together and answer on the APIP images, before the bundle is published? | Each plugin's smoke case |
   | apip-parent (image smoke) | Do the release's real images load every installed plugin? | Nothing about any plugin |

   The bundle smoke owns every check that needs to know a plugin: its configuration, the request, the expected status. It runs before a bundle is published, because a published version cannot be changed ([PDR-0004](0004-bundle-and-publishing.md) decision 5), and it is the last point where a broken set costs only a fix here. apip-parent's image smoke only enables every installed plugin and checks that Kong lists them as loaded. It must stay there, because only apip-parent has the release's real images, but it attaches no plugin to a route: a plugin with required configuration (`oidc`) would fail that for no real reason, and plugin knowledge would leak into apip-parent.

   The install is not written twice. The bundle smoke runs docker-kong's `Dockerfile.plugins.rhel10`, `apip-plugins-install` and image Dockerfiles, taken from docker-kong at the ref being tested, so the ADR-0011 install guards exist only there. This repo adds the guards for its own rules: the meta-rock installs only its rockspec, and a plugin rock installs only plugin modules.
4. **APIP upgrades:** when an APIP release changes Kong or its Lua dependencies, the adapter is moved to the candidate image, and every plugin in the current set plus the bundle smoke is re-run before that APIP release ships.

## Consequences

- The development loop is `pongo run` in a plugin repo: minutes, not an APIP build.
- Plugins are tested on the Kong and libraries users actually run.
- The bundle smoke depends on docker-kong's Dockerfiles and on the Kong RPM release for the target version. A change to how docker-kong installs plugins is tested here by pointing the smoke at that docker-kong branch.
- We maintain a small adapter, and must re-check it when Pongo changes. Pinning Pongo makes that a deliberate step.
- Pongo's test image builds Kong's dev rocks with `make dependencies`, which needs a C toolchain, OpenSSL headers and a Rust toolchain (`lua-reqwest`). The mtls-auth pilot found every package in the RHEL 10 UBI repositories; the test image builds in about two minutes in CI, so no prebuilt image is needed yet.

## Alternatives Considered

- **Test through an APIP image build.** Slow, and couples plugin work to apip-parent. Rejected.
- **Plain Pongo on upstream Kong 3.9.** No setup, but not the Kong we ship; misses library differences. Rejected.
- **Our own test harness without Pongo.** Reimplements what Pongo does (test image, dependencies, `spec.helpers` wiring) and leaves Kong's documented workflow. Rejected.
- **Fork Pongo.** Heavier to keep current than an adapter on a pinned commit. Revisit if the adapter grows large.

## References

- [Kong: add plugin testing](https://developer.konghq.com/custom-plugins/get-started/add-plugin-testing/)
- [Kong PDK reference](https://developer.konghq.com/gateway/pdk/reference/)
- [Kong Pongo](https://github.com/Kong/kong-pongo)
