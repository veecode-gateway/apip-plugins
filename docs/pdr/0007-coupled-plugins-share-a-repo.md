# PDR-0007: Coupled Plugins Share a Repo

- **Status:** Accepted (2026-11-30)
- **Date:** 2026-11-30
- **Deciders:** VeeCode APIP team

## Context

[PDR-0003](0003-workspace-and-plugin-repos.md) gives every plugin its own repo, and [PDR-0002](0002-naming-and-versioning.md) its own rock and version. That fits a plugin that stands alone. Some candidates in the [roadmap](../../ROADMAP.md) do not:

- `mtls-acl` decides on what `mtls-auth` read from the client certificate. It must run after `mtls-auth`, and it is only safe if it reads that data from where `mtls-auth` put it, not from a header the client can send.
- `oidc-acl` does the same with the user's roles from `oidc`, and its rewrite needs a matching change in `oidc`.

In separate repos, each of these changes is two commits, two tags and two rocks that only work together, and the bundle has to pin a pair of versions nobody tested apart. The regression test that matters most, a spoofed header with both plugins on the same route, needs both plugins in one test run.

## Decision

1. **Plugins are coupled when one cannot work, or is not safe, without the other.** Signs: one reads what the other writes (`kong.ctx.shared`, a header), their priorities must keep an order, or a fix in one needs a change in the other. Being used together often is not enough. The roadmap records which plugins are coupled; today they are `apip-mtls-auth` with `apip-mtls-acl`, and `apip-oidc` with `apip-oidc-acl`.
2. **Coupled plugins live in one repo and ship as one rock, with one version.** The repo holds `kong/plugins/apip-<base>/` and `spec/apip-<base>/` for each plugin, and one rockspec that lists the modules of all of them. One tag publishes them together, so a version of one plugin never exists without the matching version of the other.
3. **The repo and the rock are named after the family: `apip-plugin-<family>`.** The family name is the shared prefix of the plugins' base names ([PDR-0002](0002-naming-and-versioning.md) decision 1): `apip-plugin-mtls` for `apip-mtls-auth` and `apip-mtls-acl`; `apip-plugin-oidc` for `apip-oidc` and `apip-oidc-acl`. Each plugin keeps its own Kong plugin name. A repo that already published a rock under a single plugin's name is renamed when the second plugin joins it; the bundle pins the new rock, and the old rock is withdrawn from luarocks.org once no bundle version still in use pins it. This adds a case to [PDR-0004](0004-bundle-and-publishing.md) decision 8: an old name left with no successor misleads whoever finds it. Installing a bundle version that pins the old rock fails after that, so the withdrawal waits until no supported APIP release uses such a bundle.
4. **The version follows the plugin the others depend on.** It is that plugin's upstream version plus our fourth part (`mtls-auth` upstream `1.0.0`, so `apip-plugin-mtls` `1.0.0.2`; `oidc` upstream `1.4.0`, so `apip-plugin-oidc` `1.4.0.1`). A renamed repo continues the fourth part where the old rock stopped. Each handler keeps its own upstream `VERSION`.
5. **Each fork keeps its own upstream remote**, named `upstream-<upstream plugin name>` (`upstream-mtls-auth`). The second fork's history is merged in once, as unrelated history, so `git log --follow` on the plugin's files still shows where the code came from. `LICENSE` and `NOTICE` cover every upstream in the repo.
6. **The repo's specs include the plugins together.** Besides `spec/apip-<base>/` for each plugin, `spec/<family>/` holds the specs that enable both, starting with the regression specs for the way they depend on each other (the spoofed-header cases).
7. **Everything else is unchanged.** The repo has one `test.yml`, one `release.yml` and one `CHANGELOG.md`, like any plugin repo ([PDR-0003](0003-workspace-and-plugin-repos.md)); the changelog has one section per version, saying which plugin each change is in. The bundle pins the one rock. The bundle smoke test still needs one case per Kong plugin.

## Consequences

- A change across a coupled pair is one commit, one test run and one release.
- A rock name no longer names a single Kong plugin. The bundle smoke test, and apip-parent's image smoke, take the plugin names from the `kong.plugins.apip-<base>.handler` modules a rock installs, not from the rock name. A plugin rock may install modules under `kong.plugins.apip-<base>.*` for each plugin it holds, and nothing else ([PDR-0004](0004-bundle-and-publishing.md) decision 2).
- Nobody can install `apip-mtls-acl` without `apip-mtls-auth`. That is the point: it does nothing useful alone. Enabling stays per plugin (`KONG_PLUGINS`).
- After the rename, `apip-plugin-mtls-auth` `1.0.0.1-1` was an orphan on luarocks.org until it was withdrawn on 2026-11-30 (decision 3), once docker-kong pinned `apip-plugins` `0.3.0-1`. `apip-plugins` `0.1.1-1`, which pins it, no longer installs. Its repo's GitHub URL redirects.
- A plugin that only depends on a library, or that is merely popular alongside another, stays in its own repo.

## Alternatives Considered

- **Separate repos, with the bundle pinning a tested pair.** The status quo. Every coupled change is coordinated by hand across two releases, and the joint regression test has no home. Rejected.
- **One repo, two rocks with the same version.** Keeps one rock per plugin, but the publish workflow would have to publish two rockspecs per tag, and two rocks that must always match are one rock in practice. Rejected.
- **Keep the first plugin's name for the repo and rock** (`apip-plugin-mtls-auth` holding `mtls-acl` too). No rename, but the name then hides half of what the rock installs. Rejected for the family name.
- **One repo for every plugin.** Rejected in [PDR-0003](0003-workspace-and-plugin-repos.md); unrelated plugins keep their own repos and releases.

## References

- [PDR-0002](0002-naming-and-versioning.md): names and versions
- [PDR-0003](0003-workspace-and-plugin-repos.md): repo shape
- [ROADMAP.md](../../ROADMAP.md): `mtls-acl` and `oidc-acl`
