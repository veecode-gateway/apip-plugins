# PDR-0002: Naming and Versioning

- **Status:** Accepted (2026-11-29)
- **Date:** 2026-11-29
- **Deciders:** VeeCode APIP team

## Context

A Kong plugin has several names: the name Kong loads, the LuaRocks rock name, the git repo name, and the local directory. Community plugins usually use `kong-plugin-<name>` for the rock and the repo. For the plugins we fork, those rock names are already taken on luarocks.org (`kong-plugin-oidc`, `kong-plugin-mtls-auth`, `kong-plugin-oidc-acl`).

What Kong and its tooling actually require (checked 2026-11-29):

- **Kong loads plugins by module path.** For each name in `KONG_PLUGINS` it requires `kong.plugins.<name>.handler` (`kong/db/dao/plugins.lua` in Kong 3.10), and the schema's `name` must match. The rock name is never read.
- **Kong's plugin docs** ask for `kong/plugins/<name>/handler.lua`, `schema.lua` and `spec/<name>/`; they set no rock or repo naming rule.
- **Pongo** uses the `kong-plugin-` prefix only as a fallback: when `pongo init` finds no `kong/plugins/<name>` directory, it guesses the plugin name from a working directory called `kong-plugin-<name>`. Our repos always have that directory.
- **Kong only loads a plugin whose handler `VERSION` is `x.y.z`.** It parses the string with the `version` library, refuses to load the plugin when there is a fourth part (`1.0.0.1`), and trims any suffix (`1.0.0-apip.1` becomes `1.0.0`) before the Admin API reports it (`kong/db/dao/plugins.lua` in Kong 3.10; found by the mtls-auth pilot).
- **Hybrid mode** compares a plugin's `VERSION` between control and data planes by major and minor only (`kong/clustering/compat/version.lua`).

So `kong-plugin-` is a convention, not a requirement.

## Decision

1. **Kong plugin name: never changed.** A fork keeps upstream's plugin name (`mtls-auth`, `oidc`), because users' `KONG_PLUGINS` settings and stored plugin configuration refer to it. A plugin we write gets a short name with no `apip-` prefix.
2. **One VeeCode name everywhere else: `apip-plugin-<kong plugin name>`.** It is the rock name, the GitHub repo name in `veecode-gateway`, and the clone directory under `plugins/` ([PDR-0003](0003-workspace-and-plugin-repos.md)). Example: plugin `mtls-auth`, rock and repo `apip-plugin-mtls-auth`. Forks moved from `veecode-platform` are renamed on transfer; GitHub redirects the old URL.
   *Note, 2026-11-30:* coupled plugins share one repo and one rock, named after their family ([PDR-0007](0007-coupled-plugins-share-a-repo.md)).

3. **Modules:** a plugin rock installs modules under `kong.plugins.<name>.*` only.
4. **Plugin versions: upstream version plus our release number as a fourth part.** Upstream `1.4.0`, our first release: `1.4.0.1`, our next: `1.4.0.2`. A plugin with no usable upstream version starts from its rockspec version (`1.0-5` becomes `1.0.5`). A plugin we write uses plain `X.Y.Z`.
   - Git tag: `v1.4.0.1`.
   - Rock version: `1.4.0.1-1`. The revision after the dash goes up only for a rockspec-only fix that reuses the same tag (`1.4.0.1-2`).
   - `handler.lua` `VERSION`: upstream's `x.y.z` (`1.4.0`), because Kong loads nothing else. The Admin API therefore shows the upstream version; `luarocks list` shows the full one.
   - When we rebase on a new upstream version, the fourth part restarts at 1 (`1.5.0.1`).
5. **Bundle versions:** the `apip-plugins` meta-rock uses semver `X.Y.Z`, rock revision always `-1`, tag `vX.Y.Z`. It never gets a revision bump: any change is a new `X.Y.Z` ([PDR-0004](0004-bundle-and-publishing.md)).
   - **Major:** a plugin is removed, or a plugin's configuration changes incompatibly (both break users who enabled it).
   - **Minor:** a plugin is added, or a plugin gains features.
   - **Patch:** fixes and library bumps.
   - `0.0.0` is an empty set that only reserves the name.

## Consequences

- Our rocks never collide with upstream rocks, and a search for `apip-plugin` lists exactly what VeeCode publishes.
- A fork's repo name no longer matches upstream's. The `upstream` git remote and the roadmap record the link.
- The fourth version part tells at a glance which upstream release a fork is based on.
- The Admin API cannot tell two of our releases of the same upstream version apart; the rock version in the image can.

## Alternatives Considered

- **Keep `kong-plugin-<name>` and publish under the `veecode` account.** The names already belong to other accounts on luarocks.org, so an install by plain name would resolve to their rock or be ambiguous. Rejected.
- **Rename the Kong plugin (`apip-mtls-auth`).** Breaks every existing configuration that enables the plugin. Rejected.
- **Our own semver per fork (`1.0.0`, `1.1.0`, …).** Loses the link to the upstream version. Rejected.

## References

- [Kong: set up a plugin project](https://developer.konghq.com/custom-plugins/get-started/set-up-plugin-project/)
- [Kong Pongo](https://github.com/Kong/kong-pongo)
- [PDR-0004](0004-bundle-and-publishing.md): how versions are published
