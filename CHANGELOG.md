# Changelog

Each entry is a release of the `apip-plugins` meta-rock: the plugin rocks that changed and the APIP image versions the set was tested against.

## Unreleased

- Repo set up: contract (README), meta-rockspec with an empty set, candidate roadmap.
- Reusable `publish-rock.yml` workflow publishes rocks to luarocks.org (account `veecode`) and attaches them to GitHub releases; `release.yml` runs it for this repo's tags.
- Roadmap reorganised into a migration plan: a single-plugin pilot (`mtls-auth`) validates the path before the other plugins.
- Plugin standards recorded as Plugin Decision Records (`docs/pdr/`, PDR-0001 to PDR-0006): naming and versioning, workspace and repo shape, bundle and publishing, testing with Pongo against `veecode/kong`, changelogs.
- `CLAUDE.md` for plugin sessions; plugin repos are cloned under the gitignored `plugins/`.
- README slimmed to the contract and how-to; decisions moved to the PDRs. Roadmap phase 1 reworked around the PDRs and a Pongo adapter.

## 0.0.0

- Empty set. Reserves the `apip-plugins` name on luarocks.org and is the first run of the publish workflow. Not for use by apip-parent.
