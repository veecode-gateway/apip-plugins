# apip-plugins

The bundle of optional Kong plugins built into [VeeCode APIP](https://github.com/veecode-gateway/apip-parent) images (`veecode/kong`, regular and distroless).

This repo holds everything about plugins: which ones APIP ships, the exact version of each, the plugin forks, upstream tracking, testing against APIP's Kong, publishing, and the decisions behind all of it. apip-parent's [ADR-0011](https://github.com/veecode-gateway/apip-parent/blob/main/docs/adr/0011-apip-plugins-luarocks-distribution.md) records the only thing apip-parent knows about it.

## Plugins in the set

`apip-plugins` `1.0.0`. Each plugin's README, at the tag of the rock version in the set, is its reference ([PDR-0008](docs/pdr/0008-plugin-documentation.md)); how-to guides belong to the APIP product documentation. Candidates and plans are in [ROADMAP.md](ROADMAP.md).

| Kong plugin | Rock (repo) | Version | Reference |
| --- | --- | --- | --- |
| `apip-mtls-auth` | [`apip-plugin-mtls`](https://github.com/veecode-gateway/apip-plugin-mtls) | `1.0.0.3-1` | [README](https://github.com/veecode-gateway/apip-plugin-mtls/blob/v1.0.0.3/README.md#apip-mtls-auth), full |
| `apip-mtls-acl` | [`apip-plugin-mtls`](https://github.com/veecode-gateway/apip-plugin-mtls) | `1.0.0.3-1` | [README](https://github.com/veecode-gateway/apip-plugin-mtls/blob/v1.0.0.3/README.md#apip-mtls-acl), full |
| `apip-oidc` | [`apip-plugin-oidc`](https://github.com/veecode-gateway/apip-plugin-oidc) | `1.4.0.6-1` | [README](https://github.com/veecode-gateway/apip-plugin-oidc/blob/v1.4.0.6/README.md), full |
| `apip-oidc-acl` | [`apip-plugin-oidc`](https://github.com/veecode-gateway/apip-plugin-oidc) | `1.4.0.6-1` | [README](https://github.com/veecode-gateway/apip-plugin-oidc/blob/v1.4.0.6/README.md#apip-oidc-acl), full |

The `apip-oidc` README at `v1.4.0.6` still carries some of upstream's text; the rewritten reference ships with the next release.

## The contract with apip-parent

apip-parent knows exactly one thing about this repo: **the version of the `apip-plugins` rock.** The APIP image build runs:

```bash
luarocks install apip-plugins <version>
```

`apip-plugins` is a meta-rock on luarocks.org: no code, only `==` pins on the exact plugin rocks in the set. Everything else stays here. If an APIP release needs something from this repo, the answer is a new `apip-plugins` version.

## Plugins are opt-in

Installing a plugin does not enable it. Operators enable each one explicitly:

```bash
KONG_PLUGINS=bundled,apip-mtls-auth,apip-mtls-acl,apip-oidc,apip-oidc-acl
```

## Decisions

How plugins are named, developed, tested, published and recorded is decided in [Plugin Decision Records](docs/pdr/README.md):

| PDR | Decides |
| --- | --- |
| [0001](docs/pdr/0001-plugin-decision-records.md) | PDRs themselves, and the boundary with apip-parent's ADRs |
| [0002](docs/pdr/0002-naming-and-versioning.md) | `apip-<base>` Kong plugin names; `apip-plugin-<base>` rocks and repos; four-part plugin versions; bundle semver |
| [0003](docs/pdr/0003-workspace-and-plugin-repos.md) | Plugin repos cloned under `plugins/`; repo shape; fork branch model |
| [0004](docs/pdr/0004-bundle-and-publishing.md) | The meta-rock, rules for rocks in the set, the publish workflow, releasing a bundle |
| [0005](docs/pdr/0005-plugin-testing.md) | Pongo against `veecode/kong` through an adapter; test levels |
| [0006](docs/pdr/0006-changelogs.md) | Detailed changelogs per plugin; one line per change upward |
| [0007](docs/pdr/0007-coupled-plugins-share-a-repo.md) | Coupled plugins share one repo, one rock and one version |
| [0008](docs/pdr/0008-plugin-documentation.md) | Each plugin's README is its reference; short for close forks, full for changed ones |

## Working here

Starting plugin sessions in this directory keeps their context on plugins; it is a suggestion, not a rule. Clone the plugin repos you work on under `plugins/` (gitignored):

```bash
git clone git@github.com:veecode-gateway/apip-plugin-mtls.git plugins/apip-plugin-mtls
```

To refresh a fork against upstream:

```bash
git -C plugins/<repo> remote add upstream https://github.com/<owner>/<repo>.git   # once
git -C plugins/<repo> fetch upstream
git -C plugins/<repo> rev-list --left-right --count upstream/<default>...veecode  # behind  ahead
git -C plugins/<repo> log --oneline veecode..upstream/<default>                   # not yet reviewed
```

For libraries, compare the pinned rock version with the latest published one and read its changelog, security fixes first.

## Publishing

Every rock is published to the luarocks.org account [`veecode`](https://luarocks.org/modules/veecode) by [`publish-rock.yml`](.github/workflows/publish-rock.yml) when a `v*` tag is pushed. A plugin repo publishes with this caller ([PDR-0004](docs/pdr/0004-bundle-and-publishing.md)):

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

Apache License 2.0; see [LICENSE](LICENSE) and [NOTICE](NOTICE). Each plugin and library in the set keeps its own license.
