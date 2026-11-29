# Changelog

Each entry is a release of the `apip-plugins` meta-rock: the plugin rocks that changed and the APIP image versions the set was tested against.

## Unreleased

- Repo set up: contract (README), meta-rockspec with an empty set, candidate roadmap.
- Reusable `publish-rock.yml` workflow publishes rocks to luarocks.org (account `veecode`) and attaches them to GitHub releases; `release.yml` runs it for this repo's tags.
- Roadmap reorganised into a migration plan: a single-plugin pilot (`mtls-auth`) validates the path before the other plugins.

## 0.0.0

- Empty set. Reserves the `apip-plugins` name on luarocks.org and is the first run of the publish workflow. Not for use by apip-parent.
