# PDR-0006: Changelogs

- **Status:** Accepted (2026-11-29)
- **Date:** 2026-11-29
- **Deciders:** VeeCode APIP team

## Context

Changes happen at three levels: inside a plugin, in the bundle (which plugin versions it pins), and in an APIP release (which bundle it installs). apip-parent keeps its own markdown changelogs ([apip-parent ADR-0003](https://github.com/veecode-gateway/apip-parent/blob/main/docs/adr/0003-simplified-changelog-in-parent.md)); plugin detail does not belong there.

## Decision

1. **Each plugin repo keeps a detailed `CHANGELOG.md`**, one section per version (`## 1.0.0.1`), with `Security`, `Fixed`, `Changed` and `Added` lists as needed. For a fork, the first entry lists every patch we carry on top of upstream, and later entries note upstream changes we took in.
2. **apip-plugins' [`CHANGELOG.md`](../../CHANGELOG.md) keeps one entry per bundle release**, with one line per plugin rock that changed: rock name, old and new version, a few words, and a link to that version in the plugin's changelog. It also names the APIP versions the bundle was tested against. Example:

   ```markdown
   ## 0.2.0

   Tested on APIP 3.10.0-veecode.13.

   - `apip-plugin-mtls-acl` added at `1.0.0.1-1`: fixes the plugin-priority ACL bypass ([changelog](https://github.com/veecode-gateway/apip-plugin-mtls-acl/blob/v1.0.0.1/CHANGELOG.md)).
   - `apip-plugin-mtls-auth` `1.0.0.1-1` → `1.0.0.2-1`: documents the nginx client-certificate settings ([changelog](https://github.com/veecode-gateway/apip-plugin-mtls-auth/blob/v1.0.0.2/CHANGELOG.md)).
   ```

3. **apip-parent records one line per APIP release** in `DOCKER-CHANGELOG.md`: the `apip-plugins` version it installs, linked to that entry here. Writing that line is apip-parent release work, not plugin work.
4. **Plugin sessions never edit apip-parent changelogs** ([PDR-0003](0003-workspace-and-plugin-repos.md)).
5. **Security fixes float all the way up.** A plugin security fix is named in the bundle line, and the APIP release that picks up the bundle mentions it in its release notes.

## Consequences

- Each level stays readable: a reader follows links down for detail.
- Two extra lines per plugin change (one here, sometimes one in release notes); everything else stays in the plugin repo.

## Alternatives Considered

- **One changelog for everything in apip-plugins.** Mixes plugins' histories and loses them when a plugin is dropped. Rejected.
- **Plugin details in apip-parent's changelogs.** Rejected: it is the leak this repo exists to prevent.

## References

- [apip-parent ADR-0003](https://github.com/veecode-gateway/apip-parent/blob/main/docs/adr/0003-simplified-changelog-in-parent.md)
