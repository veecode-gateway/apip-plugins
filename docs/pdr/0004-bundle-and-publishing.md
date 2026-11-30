# PDR-0004: Bundle and Publishing

- **Status:** Accepted (2026-11-29)
- **Date:** 2026-11-29
- **Deciders:** VeeCode APIP team

## Context

[apip-parent ADR-0011](https://github.com/veecode-gateway/apip-parent/blob/main/docs/adr/0011-apip-plugins-luarocks-distribution.md) fixes the contract: the APIP image build runs `luarocks install apip-plugins <version>` and knows nothing else. This PDR decides what that rock is, which rocks may be in it, and how rocks are published.

## Decision

1. **The bundle is a meta-rock.** `apip-plugins` contains no code. Its rockspec lists the exact rock version of every plugin in the set, revision included (`"apip-plugin-mtls-auth == 1.0.0.1-1"`), one per line with a comment on why it is there. Library dependencies are not listed in it; each plugin rockspec pins its own.
   - [`apip-plugins-scm-1.rockspec`](../../apip-plugins-scm-1.rockspec) is the working copy.
   - A release copies it to `rockspecs/apip-plugins-X.Y.Z-1.rockspec` with `version = "X.Y.Z-1"` and `source.tag = "vX.Y.Z"`.
   - The rock installs nothing but its rockspec. luarocks installs as docs every `README*`, `LICENSE*`, `COPYING*` and `*.md` file in the build directory (`install_default_docs` in `luarocks/build.lua`), so `source.dir` is `apip-plugins/rock`, a directory that holds none. Versions `0.0.0-1` and `0.1.0-1` lacked this and installed this repo's Markdown files and `LICENSE` into the image. The bundle smoke test fails if the rock installs anything else.
2. **Rules for a rock in the set.** Every plugin rock must:
   - be pure Lua (`builtin` build type, no compiler);
   - install modules under `kong.plugins.apip-<base>.*` only ([PDR-0002](0002-naming-and-versioning.md)), for each Kong plugin it holds: one, or a coupled set ([PDR-0007](0007-coupled-plugins-share-a-repo.md));
   - pin every dependency to an exact rock version with its revision (`"lua-resty-jwt == 0.2.3-0"`), and only to libraries that do not replace a rock Kong already ships. The APIP build fails if installing the set adds or changes a rock that was already installed, and apip-parent's SBOM generator fails on any looser pin (ADR-0011 decision 6), because only an exact pin tells it what the build installs;
   - not bring library modules whose names clash with modules already in the APIP image;
   - pass its tests on the APIP version the set targets ([PDR-0005](0005-plugin-testing.md)).
3. **Plugins are opt-in.** Nothing is added to Kong's `bundled` list; operators enable each plugin with `KONG_PLUGINS=bundled,apip-<base>,…`.
4. **One publisher: the luarocks.org account [`veecode`](https://luarocks.org/modules/veecode).** All rocks, the meta-rock and every plugin, are published by one reusable workflow, [`publish-rock.yml`](../../.github/workflows/publish-rock.yml), with the `veecode-gateway` org secret `LUAROCKS_API_KEY`. Nobody uploads by hand. On a pushed `vX.Y.Z` tag the workflow:
   1. finds the single rockspec named `<package>-X.Y.Z-<rev>.rockspec`, and checks that its package is `apip-plugins` or `apip-plugin-<base>` and that its `source.tag` is the pushed tag;
   2. runs `luarocks lint`, `luarocks pack` and `luarocks upload`;
   3. attaches the same `.src.rock` to the GitHub release for the tag, creating the release if needed.

   Re-running it is safe: a version already on luarocks.org is not uploaded again, and its published `.src.rock` is attached instead. Plugin repos call it from their `release.yml` ([PDR-0003](0003-workspace-and-plugin-repos.md)).
5. **Tags are immutable once published.** A `v*` tag-protection ruleset applies to this repo and every plugin repo. A broken release is fixed with a new version, never by moving a tag or using `luarocks upload --force`.
6. **Releasing a bundle:**
   1. Update the dependencies in `apip-plugins-scm-1.rockspec`.
   2. Run the bundle smoke test against the target APIP image(s) ([PDR-0005](0005-plugin-testing.md)).
   3. Copy it to `rockspecs/apip-plugins-X.Y.Z-1.rockspec`.
   4. Add the `CHANGELOG.md` entry ([PDR-0006](0006-changelogs.md)) and commit.
   5. Tag `vX.Y.Z` and push the tag; the [Release](../../.github/workflows/release.yml) workflow publishes it.
   6. apip-parent picks up the new version in its next release plan.
7. **The meta-rock never gets a new revision.** apip-parent pins the full rock version (`0.1.0-1`, ADR-0011 decision 3), and a new revision of the same version could change the pins under it. Any change to the bundle, including a rockspec-only fix, is a new `X.Y.Z` with revision `-1`.
8. **Published versions stay published.** A broken or superseded version is fixed by a newer one and marked in `CHANGELOG.md`; it is not deleted. A version may be withdrawn from luarocks.org only when installing it does harm (a security hole, a leaked secret, or an install that breaks the image), and only after no APIP release or apip-parent pin uses it, since a build that pins a deleted version fails. A rock replaced by a renamed one is also withdrawn, under the same condition ([PDR-0007](0007-coupled-plugins-share-a-repo.md) decision 3). Withdrawal is done by hand on luarocks.org by a `veecode` account holder, and recorded in `CHANGELOG.md`. Its tag and GitHub release stay (decision 5).

## Consequences

- One account and one workflow for every rock; the checks (name, tag, lint) apply to all of them the same way.
- Whoever holds `LUAROCKS_API_KEY` can replace any `veecode` rock with `--force`, so the key is effectively our signing key. It lives only in the org secret.
- `v0.0.0` was moved once, before tag protection existed, because its first run had published nothing. That is the last time a tag moves.

## Alternatives Considered

- **Publish from each repo with its own key.** More secrets, and checks would drift. Rejected.
- **GitHub release URLs only.** Not discoverable, and dependencies still come from luarocks.org. Kept as a mirror.
- **List libraries in the meta-rock too.** Duplicates the plugin rockspecs and lets them disagree. Rejected.

## References

- [apip-parent ADR-0011](https://github.com/veecode-gateway/apip-parent/blob/main/docs/adr/0011-apip-plugins-luarocks-distribution.md)
- [luarocks.org account `veecode`](https://luarocks.org/modules/veecode)
