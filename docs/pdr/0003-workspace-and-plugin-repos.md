# PDR-0003: Workspace and Plugin Repos

- **Status:** Accepted (2026-11-29)
- **Date:** 2026-11-29
- **Deciders:** VeeCode APIP team

## Context

apip-parent is a filesystem root with its child repos cloned inside it and gitignored (`kong/`, `docker-kong/`, `apip-plugins/`, …). Each plugin is its own repo, so the plugin repos need a place in that tree. Two options:

- **Siblings** of apip-plugins, under apip-parent: every new plugin needs a line in apip-parent's `.gitignore` and an entry in its CLAUDE.md, so plugin work leaks into apip-parent.
- **Nested** under apip-plugins: apip-parent already ignores `/apip-plugins/`, so nothing in apip-parent changes when a plugin is added.

Plugin work also has its own rules: its own changelogs ([PDR-0006](0006-changelogs.md)), tests ([PDR-0005](0005-plugin-testing.md)) and releases. A session started in apip-parent picks up apip-parent's rules (changelogs, release plans), which do not apply to plugins.

## Decision

1. **Plugin repos are cloned under `apip-plugins/plugins/<repo>/`**, gitignored by apip-plugins. The directory name is the repo name ([PDR-0002](0002-naming-and-versioning.md)):

   ```bash
   git clone git@github.com:veecode-gateway/apip-plugin-mtls-auth.git plugins/apip-plugin-mtls-auth
   ```

2. **Plugin work follows apip-plugins' rules**, set by its [CLAUDE.md](../../CLAUDE.md), wherever the session started. Starting it in apip-plugins (or inside a plugin repo) is suggested, to keep the session's context on plugins, but not required. Claude Code also loads apip-parent's CLAUDE.md, because it is a parent directory; apip-plugins' CLAUDE.md states that plugin work never edits apip-parent files or changelogs, and apip-parent's CLAUDE.md says the same in its apip-plugins section.

   *Note, 2026-11-30:* this decision first required plugin work to start in apip-plugins, never in apip-parent; that is now a suggestion. The rule that plugin work never edits apip-parent files is unchanged.

3. **Every plugin repo has the same shape:**

   ```pre
   apip-plugin-<name>/
   ├── kong/plugins/<name>/        # handler.lua, schema.lua, other modules
   ├── spec/<name>/                # busted specs (PDR-0005)
   ├── apip-plugin-<name>-<version>-1.rockspec
   ├── .pongo/pongorc              # Pongo dependencies (postgres, …)
   ├── .github/workflows/
   │   ├── test.yml                # Pongo tests on push and PR
   │   └── release.yml             # calls apip-plugins' publish-rock.yml on v* tags
   ├── CHANGELOG.md                # detailed, per version (PDR-0006)
   ├── README.md                   # what it does, config, Kong settings it needs
   ├── LICENSE                     # upstream's license, kept
   └── NOTICE                      # when upstream has one, or we add attribution
   ```

   Coupled plugins share one such repo, with a `kong/plugins/<name>/` and a `spec/<name>/` for each ([PDR-0007](0007-coupled-plugins-share-a-repo.md)).

4. **Each plugin repo owns its CI and its releases** (added 2026-11-30). Its own `test.yml` runs on its pushes and pull requests, and its own `release.yml` publishes its rock when a `v*` tag is pushed there. Nothing in apip-plugins or in another plugin repo triggers, orders or gates them, and a plugin release does not wait for a bundle release. The two workflows call apip-plugins' reusable `test-plugin.yml` and `publish-rock.yml`, so the Pongo adapter and the publishing checks are the same everywhere ([PDR-0004](0004-bundle-and-publishing.md), [PDR-0005](0005-plugin-testing.md)); what runs, and when, is the plugin repo's.
5. **Forks carry our code and keep track of upstream:**
   - The default branch (`main`) is ours: it holds upstream's history plus our commits, and tags and releases are cut from it. Many upstreams are abandoned, so a fork must be able to move on without them.
   - Upstream stays an `upstream` git remote. New upstream commits are reviewed and merged into `main` when we want them; `git log main..upstream/<default>` lists what we have not taken, and `git diff upstream/<default>...main` what we added.
   - Our commits use the `fix(apip):` / `feat(apip):` prefixes, so they stand out from upstream's in `git log`.
   - Fixes are proposed upstream when upstream is alive.
   - Our repos live in the `veecode-gateway` org with a `v*` tag-protection ruleset.
6. **Libraries are not forked.** Actively maintained Lua libraries (`lua-resty-openidc`, `lua-resty-jwt`) are pinned with `==` in plugin rockspecs from their published rocks. A library is forked only if its upstream goes inactive or disappears; it then follows this PDR too.

## Consequences

- A session in apip-plugins sees the PDRs, the roadmap and every cloned plugin; apip-parent sees none of it.
- The tree is three levels deep (apip-parent → apip-plugins → plugin). Tools that look for the nearest `.git` handle that; commands must target the right repo (`git -C plugins/<repo> …`).
- Nobody has to clone every plugin; clone the ones you work on.

## Alternatives Considered

- **Siblings under apip-parent.** Rejected: plugin work would edit apip-parent for every plugin.
- **One repo with all plugins (a true monorepo).** Simpler to clone, but forks lose their GitHub fork relation and per-plugin history, and every plugin shares one tag namespace. Rejected.
- **Clones outside apip-parent.** Avoids loading apip-parent's CLAUDE.md, but breaks the single-root layout every other repo follows. Rejected; the CLAUDE.md override is enough.

## References

- [PDR-0002](0002-naming-and-versioning.md): names
- apip-parent [CLAUDE.md](https://github.com/veecode-gateway/apip-parent/blob/main/CLAUDE.md): the directory layout
