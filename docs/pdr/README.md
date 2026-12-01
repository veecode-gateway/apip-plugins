# Plugin Decision Records

Decisions about the APIP plugin bundle and the plugins in it: how plugins are named, developed, tested, published, and recorded. See [PDR-0001](0001-plugin-decision-records.md) for the format.

apip-parent's architecture decisions are ADRs and live in [apip-parent `docs/adr/`](https://github.com/veecode-gateway/apip-parent/tree/main/docs/adr). The only ADR about plugins is [ADR-0011](https://github.com/veecode-gateway/apip-parent/blob/main/docs/adr/0011-apip-plugins-luarocks-distribution.md): apip-parent installs one pinned version of the `apip-plugins` rock. Everything behind that pin is decided here.

| PDR | Title | Status |
| --- | --- | --- |
| [0001](0001-plugin-decision-records.md) | Plugin Decision Records | Accepted |
| [0002](0002-naming-and-versioning.md) | Naming and Versioning | Accepted |
| [0003](0003-workspace-and-plugin-repos.md) | Workspace and Plugin Repos | Accepted |
| [0004](0004-bundle-and-publishing.md) | Bundle and Publishing | Accepted |
| [0005](0005-plugin-testing.md) | Plugin Testing | Accepted |
| [0006](0006-changelogs.md) | Changelogs | Accepted |
| [0007](0007-coupled-plugins-share-a-repo.md) | Coupled Plugins Share a Repo | Accepted |
| [0008](0008-plugin-documentation.md) | Plugin Documentation | Accepted |
