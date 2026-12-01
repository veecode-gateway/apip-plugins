# PDR-0008: Plugin Documentation

- **Status:** Accepted (2026-12-01)
- **Date:** 2026-12-01
- **Deciders:** VeeCode APIP team

## Context

Operators configure each plugin in the set through its schema, and they need a reference that matches the version their APIP image installs. Until now each plugin repo kept upstream's README and edited it as fields changed. That works while a fork stays close to upstream. It stops working once we change the configuration: `apip-oidc` `1.4.0.6` retypes twelve fields, removes two and adds eighteen, and its README still carried upstream text about Kong 0.11, memcached sessions and a redirect URI it no longer computes. `apip-mtls-auth` and `apip-mtls-acl` were ported to the Kong 3.x API and got new priorities and security fixes, so their READMEs were already ours.

There are also two kinds of reader: an operator who needs every field of one version, and a user who needs a how-to ("protect an API with Keycloak"). One document serves both badly.

## Decision

1. **The plugin repo's README is the reference.** It is versioned with the code, so the README at a release tag documents exactly that rock version. Links to it from elsewhere point at a tag, not at `main`.
2. **A fork that keeps upstream's configuration and behavior has a short README.** It says what the plugin is, how to enable it under its `apip-<base>` name, links upstream's documentation at the commit or tag we forked, and has a **Differences from upstream** section listing every change an operator can notice (defaults, priorities, names, fixed behavior). The CHANGELOG stays the history; the README section is the current state.
3. **A fork whose configuration or behavior we changed, and any plugin we write, has a full README of its own.** A fork crosses that line as soon as we rename, retype or remove a field, or change behavior an operator relies on. The full README documents:
   - every configuration field: name, type, default, when it is required, and what it does, matching `schema.lua`;
   - how each flow or mode works, what the plugin passes upstream, and what it reads from other plugins;
   - caching, failure modes, and anything that fails open or closed;
   - examples with our plugin names and current types.

   Upstream text is kept only where it is still true. Each plugin's README section starts with its upstream and the point we forked from.
4. **A change to `schema.lua` updates the README in the same pull request.** Each plugin repo has a spec that fails when a configuration field is missing from the README, so the reference cannot silently fall behind.
5. **apip-plugins indexes the set.** Its README lists the plugins in the current bundle, each with its repo, the rock version and a link to the README at that version's tag, and whether the README is short (decision 2) or full (decision 3).
6. **How-to guides live in the APIP product documentation, not here.** Guides such as connecting `apip-oidc` to a given identity provider belong with apip-parent's user guides or the VeeCode documentation site, and link to a plugin README at the tag of the bundle they were written for. Where they live is apip-parent's decision.

## Consequences

- An operator reads one document per plugin, and the version on the image matches the tag the link points at.
- Today all four plugins in the set need full READMEs: `apip-oidc` and `apip-oidc-acl` changed their configuration, and `apip-mtls-auth` and `apip-mtls-acl` changed priorities and behavior. Decision 2 applies to future forks that stay close to upstream.
- Breaking changes are documented twice, by design: the CHANGELOG says what changed and how to migrate, and the README says what is true now.
- The README spec catches a missing field, not a wrong description; review still has to read the text.

## Alternatives Considered

- **Link upstream for every fork and document only our changes.** Fails for forks whose fields we retyped or removed: the reader has to combine two documents and the CHANGELOG to learn the current configuration. Kept for close forks only (decision 2).
- **A docs site generated from the schemas.** Gives field lists, not behavior, caching or failure modes, and adds tooling. Not now; the README spec covers the drift it would prevent.
- **Plugin reference in apip-parent's guides.** Separates the reference from the code it describes, and apip-parent does not version with plugin releases ([ADR-0011](https://github.com/veecode-gateway/apip-parent/blob/main/docs/adr/0011-apip-plugins-luarocks-distribution.md)). Rejected for the reference; guides stay there (decision 6).

## References

- [PDR-0003](0003-workspace-and-plugin-repos.md): plugin repo shape
- [PDR-0006](0006-changelogs.md): changelogs
- [PDR-0007](0007-coupled-plugins-share-a-repo.md): one README per repo for coupled plugins
