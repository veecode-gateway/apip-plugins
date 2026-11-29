# apip-plugins

The set of optional Kong plugins built into [VeeCode APIP](https://github.com/veecode-gateway/apip-parent) images (`veecode/kong`, regular and distroless).

This repo holds no plugin code. It decides **which** plugins APIP ships, pins each one to an exact rock version, and owns everything that decision needs: the forks, upstream tracking, Kong compatibility, and testing. The design is recorded in apip-parent's [ADR-0011](https://github.com/veecode-gateway/apip-parent/blob/main/docs/adr/0011-apip-plugins-luarocks-distribution.md).

> **Status:** setup only. No set has been released yet; the meta-rockspec pins nothing. See [ROADMAP.md](ROADMAP.md) for the candidate plugins.

## The contract with apip-parent

apip-parent knows exactly one thing about this repo: **the version of the `apip-plugins` rock.**

`apip-plugins` is a meta-rock published to luarocks.org. It contains no code; its rockspec pins, with `==`, the exact version of every plugin rock in the set. The APIP image build runs:

```bash
luarocks install apip-plugins <version>
```

Everything else — choosing plugins, patching forks, following upstream, testing against Kong — happens here and must not leak into apip-parent. If an APIP release needs something from this repo, the answer is a new `apip-plugins` version.

## How a set is defined

[`apip-plugins-scm-1.rockspec`](apip-plugins-scm-1.rockspec) is the working copy of the set. Its `dependencies` list one plugin rock per line, exact version, with a comment on why it is there:

```lua
dependencies = {
  "lua >= 5.1",
  "apip-plugin-mtls-auth == 1.0.0.1-1",  -- mTLS client auth (Enterprise-only in Kong)
  "apip-plugin-mtls-acl == 1.0.0.1-1",   -- CN allow/deny list on top of mtls-auth
}
```

Library dependencies are not listed here. Each plugin rockspec pins the libraries it needs (for example `lua-resty-openidc == 1.8.0-1`), and luarocks installs them along with the plugin.

### Rules for a rock in the set

Every plugin rock in the set must:

- be pure Lua (`builtin` build type, no compiler);
- install plugin modules under `kong.plugins.<name>.*` only;
- pin its dependencies with `==`, and only to libraries that do not replace a rock Kong already ships. The APIP build fails if installing the set adds or changes a rock that was already installed;
- not bring library modules whose names clash with modules already in the APIP image;
- load on the Kong version of the APIP images the set is tested against.

## Plugins are opt-in

Installing a plugin does not enable it. Nothing here is added to Kong's `bundled` list; operators enable each plugin explicitly:

```bash
KONG_PLUGINS=bundled,mtls-auth,mtls-acl
```

## Forks

Plugins we maintain live in their own repos in the [`veecode-gateway`](https://github.com/veecode-gateway) org, one repo per plugin, keeping their link to upstream:

- **Branches:** the default branch mirrors upstream untouched; a `veecode` branch carries our patches on top. `git diff upstream/<default>..veecode` is always the full list of our changes.
- **Commits:** our patches use the `fix(apip):` / `feat(apip):` prefixes.
- **Rock names:** `apip-plugin-<kong plugin name>` (for example `apip-plugin-oidc`). Upstream rock names are taken on luarocks.org; the Kong plugin name itself does not change.
- **Versions:** the upstream version plus our release number as a fourth part. Upstream `1.4.0`, our first release: rock `1.4.0.1-1`, git tag `v1.4.0.1`. Upstreams without a usable version use the rockspec version (`1.0-5` becomes `1.0.5`).
- **Releases:** each `v*` tag publishes the rock to luarocks.org under the [`veecode`](https://luarocks.org/modules/veecode) account and attaches the same `.src.rock` to the GitHub release as a mirror (see [Publishing](#publishing)).
- **Upstream first:** fixes are proposed upstream when upstream is alive.

Third-party Lua **libraries** that are actively maintained (`lua-resty-openidc`, `lua-resty-jwt`) are **not forked**: plugin rockspecs pin their published upstream rocks. A library is forked only if its upstream goes inactive or disappears.

## Tracking upstream

The roadmap records, for each component, the upstream head we last reviewed. To refresh a fork:

```bash
git remote add upstream https://github.com/<owner>/<repo>.git   # once
git fetch upstream
git rev-list --left-right --count upstream/<default>...veecode  # behind  ahead
git log --oneline veecode..upstream/<default>                   # what we have not reviewed
```

For libraries, compare the pinned rock version with the latest published one and read its changelog, with security fixes first.

## Compatibility and testing

Each `apip-plugins` version claims that its set works on specific APIP versions; [CHANGELOG.md](CHANGELOG.md) lists them per release. Planned checks before a release (not built yet):

- **Per plugin**, in each fork: unit and regression tests (for example, the `mtls-acl` plugin-priority ordering).
- **Per set**, in this repo: on the target `veecode/kong` image, run `luarocks make` on the candidate rockspec the way the APIP build will install it, start Kong with every plugin enabled, and smoke-test each one.

When an APIP release changes Kong's own Lua dependencies (for example `lua-resty-session` or `lua-resty-openssl`), the current set is validated here against the candidate image before that release ships.

## Releasing a set

1. Update the dependencies in `apip-plugins-scm-1.rockspec`.
2. Run the set checks against the target APIP image(s).
3. Copy it to `rockspecs/apip-plugins-X.Y.Z-1.rockspec`, with `version = "X.Y.Z-1"` and `source.tag = "vX.Y.Z"`.
4. Add a `CHANGELOG.md` entry: rocks changed, APIP versions tested. Commit.
5. Tag `vX.Y.Z` and push the tag. The [Release](.github/workflows/release.yml) workflow publishes the rock (see [Publishing](#publishing)).
6. apip-parent picks up the new version in its next release plan.

Bump **major** when a plugin is removed or a plugin's configuration changes incompatibly (both break users who enabled it), **minor** when a plugin is added, **patch** for fixes and library bumps.

`0.0.0` is an empty set that only reserves the `apip-plugins` name on luarocks.org; apip-parent never pins it.

## Publishing

All rocks, the meta-rock and every plugin, are published under the luarocks.org account [`veecode`](https://luarocks.org/modules/veecode) by one reusable workflow, [`publish-rock.yml`](.github/workflows/publish-rock.yml). Its API key is the `veecode-gateway` org secret `LUAROCKS_API_KEY`; nobody uploads by hand.

On a pushed `vX.Y.Z` tag the workflow:

1. finds the single rockspec named `<package>-X.Y.Z-<rev>.rockspec`, and checks that its package is `apip-plugins` or `apip-plugin-<name>` and that its `source.tag` is the pushed tag;
2. runs `luarocks lint`, then `luarocks pack` and `luarocks upload`;
3. attaches the same `.src.rock` to the GitHub release for the tag, creating the release if needed.

Re-running it is safe: a version already on luarocks.org is not uploaded again.

A fork publishes by adding this caller, and needs access to the org secret:

```yaml
name: Release

on:
  push:
    tags: ["v*"]

jobs:
  publish:
    permissions:
      contents: write
    uses: veecode-gateway/apip-plugins/.github/workflows/publish-rock.yml@main
    secrets:
      LUAROCKS_API_KEY: ${{ secrets.LUAROCKS_API_KEY }}
```

## License

Apache License 2.0 — see [LICENSE](LICENSE) and [NOTICE](NOTICE). Each plugin and library in the set keeps its own license.
