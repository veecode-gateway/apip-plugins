# Bundle smoke test

Level 3 of [PDR-0005](../../docs/pdr/0005-plugin-testing.md): installs a candidate `apip-plugins` bundle on `veecode/kong` the way the APIP image build does ([ADR-0011](https://github.com/veecode-gateway/apip-parent/blob/main/docs/adr/0011-apip-plugins-luarocks-distribution.md)), starts Kong with every plugin in the set enabled, and sends one request per plugin. Every bundle release must pass it ([PDR-0004](../../docs/pdr/0004-bundle-and-publishing.md)).

## Use

```bash
tools/smoke/bundle-smoke                                         # apip-plugins-scm-1.rockspec
tools/smoke/bundle-smoke rockspecs/apip-plugins-0.1.0-1.rockspec # a release rockspec
tools/smoke/bundle-smoke 0.1.1                                   # a published version
APIP_VERSION=3.10.0-veecode.13 tools/smoke/bundle-smoke          # a candidate APIP image
```

Needs Docker, Bash 4+, `curl` and `jq`. The APIP version comes from [`tools/apip-version`](../apip-version), shared with the [Pongo adapter](../pongo/README.md).

## What it checks

1. **Install** (`Dockerfile`, `install-bundle.sh`): a builder stage on `veecode/kong` adds `git` and `unzip` and installs the bundle with luarocks into Kong's own tree; a clean stage copies the Lua tree and luarocks metadata into a fresh `veecode/kong`. A candidate rockspec is installed with `luarocks build` from a local git repo made of the working tree (tracked and new files), so luarocks fetches and lays out the source as it does for a published rock. The build fails when:
   - the install does not finish (unreachable server, missing version);
   - a rock that Kong ships is replaced or gets a second version;
   - the `apip-plugins` rock installs any file besides its rockspec (for example this repo's Markdown files as docs);
   - an `apip-plugin-<name>` rock installs modules outside `kong.plugins.<name>.*`.

   The guards compare with bash and `comm`, never `diff`: `veecode/kong` has no `diff`, and a guard built on `diff … || true` passes silently without it.
2. **Run** (`bundle-smoke`): Kong starts DB-less with `KONG_PLUGINS=bundled,<every plugin in the set>` and one route per plugin, `/smoke/<name>`. Each plugin must be in `/plugins/enabled` and answer the status its case file expects, and Kong must log no errors.

## Cases

Each plugin in the set needs `cases/<kong plugin name>.json`; the smoke test fails for a plugin without one.

```json
{ "config": {}, "expect_status": 401 }
```

`config` is the plugin configuration on its route. The route's service is Kong's own `/status` endpoint, so a request the plugin lets through gets 200. The request is a plain `GET` over HTTP with no credentials; pick a `config` and `expect_status` that show the plugin ran (`mtls-auth` rejects a request without a client certificate with 401).
