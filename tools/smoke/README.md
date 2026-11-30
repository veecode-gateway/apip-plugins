# Bundle smoke test

Level 3 of [PDR-0005](../../docs/pdr/0005-plugin-testing.md): builds the APIP images with a candidate `apip-plugins` bundle, starts Kong with every plugin in the set enabled, and sends one request per plugin. Every bundle release must pass it ([PDR-0004](../../docs/pdr/0004-bundle-and-publishing.md)).

The install and the images are not reimplemented here. The smoke takes [docker-kong](https://github.com/veecode-gateway/docker-kong)'s `Dockerfile.plugins.rhel10`, `apip-plugins-install.sh`, `Dockerfile.rhel10` and `Dockerfile.distroless.rhel10` and runs them as the APIP release does ([ADR-0011](https://github.com/veecode-gateway/apip-parent/blob/main/docs/adr/0011-apip-plugins-luarocks-distribution.md)), so the install guards exist only in docker-kong.

## Use

```bash
tools/smoke/bundle-smoke                                         # apip-plugins-scm-1.rockspec
tools/smoke/bundle-smoke rockspecs/apip-plugins-0.1.0-1.rockspec # a release rockspec
tools/smoke/bundle-smoke 0.1.1                                   # a published version
APIP_VERSION=3.10.0-veecode.13 tools/smoke/bundle-smoke          # a candidate Kong RPM release
DOCKER_KONG_DIR=../docker-kong tools/smoke/bundle-smoke          # a local docker-kong checkout
SMOKE_VARIANTS=regular tools/smoke/bundle-smoke                  # skip the distroless image
```

Needs Docker with buildx, Git, Bash 4+, `curl` and `jq`. The APIP version comes from [`tools/apip-version`](../apip-version), shared with the [Pongo adapter](../pongo/README.md); its Kong RPM must be on the kong repo's GitHub release (or set `KONG_RPM_URL`). docker-kong is cloned at `DOCKER_KONG_REF` (default `master`) unless `DOCKER_KONG_DIR` names a checkout.

## What it checks

1. **Install** (`Dockerfile`, `install-bundle.sh`): in the `base` stage of docker-kong's `Dockerfile.plugins.rhel10`, docker-kong's `apip-plugins-install` runs `luarocks install apip-plugins <version>` into Kong's own tree and exports the files it added. A candidate rockspec is served from a local rocks server and points at a git repo made of the working tree (tracked and new files), so luarocks fetches and lays out the source as it does for a published rock. The build fails when:
   - the install does not finish (unreachable server, missing version), or a rock that Kong ships is replaced or gets a second version: docker-kong's guards;
   - the `apip-plugins` rock installs any file besides its rockspec (for example this repo's Markdown files as docs);
   - an `apip-plugin-*` rock installs a module outside `kong.plugins.apip-<base>.*`, or a `kong.plugins.apip-<base>` without a handler.

   The Kong plugins in the set are the `kong.plugins.apip-<base>.handler` modules those rocks install, so a rock with several coupled plugins ([PDR-0007](../../docs/pdr/0007-coupled-plugins-share-a-repo.md)) is covered.
2. **Build**: docker-kong's `Dockerfile.rhel10` and `Dockerfile.distroless.rhel10` build both images with that tree as their `apip-plugins` build context.
3. **Run** (`bundle-smoke`), on each image: Kong starts DB-less with `KONG_PLUGINS=bundled,<every plugin in the set>` and one route per plugin, `/smoke/<name>`. Each plugin must be in `/plugins/enabled` and answer the status its case file expects, and Kong must log no errors.

apip-parent's image smoke (`scripts/kong-test-env.sh smoke`) only checks that the release's images load the installed plugins. Anything that needs a plugin's configuration is checked here.

## Cases

Each plugin in the set needs `cases/<kong plugin name>.json`; the smoke test fails for a plugin without one.

```json
{ "config": {}, "expect_status": 401 }
```

`config` is the plugin configuration on its route. The route's service is Kong's own `/status` endpoint, so a request the plugin lets through gets 200. The request is a plain `GET` over HTTP with no credentials; pick a `config` and `expect_status` that show the plugin ran (`apip-mtls-auth` rejects a request without a client certificate with 401; `apip-mtls-acl` rejects one that `apip-mtls-auth` read no certificate value for with 403; `apip-oidc` with `unauth_action` `deny` rejects a request without a session with 401, before it contacts the provider; `apip-oidc-acl` rejects one `apip-oidc` did not authenticate with 403).
