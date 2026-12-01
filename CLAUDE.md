# CLAUDE.md

Guidance for Claude Code sessions in apip-plugins and the plugin repos cloned under it.

## Scope: these rules override apip-parent's

This repo is cloned inside apip-parent, so its CLAUDE.md is loaded too. For work in this repo or in `plugins/`, **this file wins**:

- **Never edit apip-parent files**, including `KONG-CHANGELOG.md`, `DOCKER-CHANGELOG.md`, `OPENRESTY-CHANGELOG.md`, release plans and ADRs. apip-parent's changelog and release rules do not apply to plugin work.
- Starting plugin work in a session here, rather than in apip-parent, is suggested to keep the context focused, but not required.
- If plugin work seems to need a change in apip-parent, stop and say so: that is an apip-parent ADR, not a plugin change ([PDR-0001](docs/pdr/0001-plugin-decision-records.md)).
- Release and test commands from apip-parent (`scripts/kong-test-env.sh`, `LOCAL_BUILD.md`) are not used for plugins; see Testing below.

## What lives here

- `apip-plugins-scm-1.rockspec`: the working copy of the bundle (meta-rock); `rockspecs/`: released bundle rockspecs.
- `docs/pdr/`: Plugin Decision Records. Read the [index](docs/pdr/README.md) before changing how plugins are named, built, tested or published.
- `ROADMAP.md`: candidate plugins and the migration plan. `CHANGELOG.md`: one entry per bundle release.
- `.github/workflows/publish-rock.yml`: the only way rocks are published.
- `tools/pongo/`: the Pongo adapter for testing against `veecode/kong` ([README](tools/pongo/README.md)). `tools/smoke/`: the bundle smoke test ([README](tools/smoke/README.md)).
- `plugins/<repo>/`: plugin repos, each its own git repo, gitignored here.

## Rules

- **Names** ([PDR-0002](docs/pdr/0002-naming-and-versioning.md)): every Kong plugin is `apip-<base>` (`apip-mtls-auth`; a fork drops upstream's `kong-` prefix), in `kong/plugins/apip-<base>/` and its schema `name`; rock, repo and directory are `apip-plugin-<base>`; versions are upstream plus a fourth part (`1.0.0.1`, rock `1.0.0.1-1`, tag `v1.0.0.1`), but the handler `VERSION` stays upstream's `x.y.z` because Kong loads nothing else.
- **Repos** ([PDR-0003](docs/pdr/0003-workspace-and-plugin-repos.md)): target a plugin with `git -C plugins/<repo> …`; our commits go on `main` with `fix(apip):` / `feat(apip):` prefixes; upstream is the `upstream` remote, merged in when wanted. Each plugin repo owns its CI and releases.
- **Coupled plugins** ([PDR-0007](docs/pdr/0007-coupled-plugins-share-a-repo.md)): plugins that only work together (`mtls-auth` with `mtls-acl`, `oidc` with `oidc-acl`) share one repo, one rock and one version, named `apip-plugin-<family>`.
- **Publishing** ([PDR-0004](docs/pdr/0004-bundle-and-publishing.md)): never run `luarocks upload` by hand and never move or delete a pushed `v*` tag. Push a tag only when the user asks.
- **Testing** ([PDR-0005](docs/pdr/0005-plugin-testing.md)): Pongo through the adapter, against the regular `veecode/kong` image, in each plugin repo. Checks that need to know a plugin (its config, a request) belong in the bundle smoke test (`tools/smoke/`), never in apip-parent. The install guards live in docker-kong; the smoke runs them from there. Never start Docker on your own; ask first, and stop containers when done (`pongo down`).
- **Changelogs** ([PDR-0006](docs/pdr/0006-changelogs.md)): detailed in the plugin repo; one line per changed rock in this repo's `CHANGELOG.md` at bundle release.
- **Docs** ([PDR-0008](docs/pdr/0008-plugin-documentation.md)): a plugin's README is its reference; a schema change updates it in the same PR, and the README spec must pass.
- **Libraries** are not forked; pin published rocks with `==` in plugin rockspecs.
- **Licenses**: a plugin or library joins the set only with a license file that allows redistribution (Apache-2.0, MIT, BSD); a component with none stays out. A PR that changes the set updates [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md).
