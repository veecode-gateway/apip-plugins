# apip-plugins

The pinned set of optional Kong plugins built into [VeeCode APIP](https://github.com/veecode-gateway/apip-parent) images (`veecode/kong`, regular and distroless).

This repo holds no plugin code. It decides **which** plugins and Lua dependencies APIP ships, pins each one to an exact commit, and owns everything that decision needs: the forks, upstream tracking, Kong compatibility, and testing. The design is recorded in apip-parent's [ADR-0011](https://github.com/veecode-gateway/apip-parent/blob/main/docs/adr/0011-apip-plugins-pinned-plugin-set.md).

> **Status:** setup only. No set has been released yet; `plugins.lock` is empty. See [ROADMAP.md](ROADMAP.md) for the candidate plugins.

## The contract with apip-parent

apip-parent knows exactly two things about this repo:

1. **A tag.** A release of apip-plugins is a git tag (`vMAJOR.MINOR.PATCH`). docker-kong pins one tag per APIP release.
2. **`plugins.lock` at that tag.** The image build reads it and installs what it lists, nothing else.

Everything else — choosing plugins, patching forks, following upstream, testing against Kong — happens here and must not leak into apip-parent. If an APIP release needs something from this repo, the answer is a new tag.

## `plugins.lock`

One component per line, whitespace-separated, `#` starts a comment:

```pre
# name              repo                                            tag      sha
lua-resty-openidc   https://github.com/zmartzone/lua-resty-openidc  v1.8.0   4702769443c2c39be3014bd23242e1abec02dee1
```

| Column | Meaning |
| --- | --- |
| `name` | Label for humans, SBOM and logs. Usually the rock name. |
| `repo` | HTTPS clone URL. A `veecode-gateway` fork for plugins we maintain; the upstream repo for dependencies we only reference. |
| `tag` | The git tag to check out. |
| `sha` | The full 40-character commit SHA that `tag` must resolve to. Tags can move; the SHA is the pin. |

**Order matters:** lines are installed top to bottom, so dependencies come before the plugins that need them.

**Extra columns are ignored:** consumers read only the first four columns and must ignore anything after the SHA. This repo may add per-entry options there as `key=value` pairs (for example `plugins=oidc`) for its own tooling, without changing the contract with apip-parent.

### How the APIP build consumes it

For each line, in order, the docker-kong builder stage:

1. clones `repo` at `tag`, including submodules;
2. fails the build unless `HEAD` equals `sha`;
3. runs `luarocks make --deps-mode=none` on the **single** `*.rockspec` at the repo root.

`--deps-mode=none` means luarocks never fetches anything on its own: every dependency a plugin needs beyond what Kong already ships must have its own line. The result is copied into both image variants, and `plugins.lock` itself ships in the image at `/usr/local/share/apip-plugins/plugins.lock`.

### Rules for a pinned repo

Every repo listed in `plugins.lock` must:

- have exactly one `*.rockspec` at its root, buildable with the `builtin` build type (pure Lua, no compiler);
- install plugin modules under `kong.plugins.<name>.*` and library modules without clashing with modules Kong already ships;
- load on the Kong version of the APIP images the tag is tested against.

## Plugins are opt-in

Installing a plugin does not enable it. Nothing here is added to Kong's `bundled` list; operators enable each plugin explicitly:

```bash
KONG_PLUGINS=bundled,mtls-auth,mtls-acl
```

## Forks

Plugins we maintain live in their own repos in the [`veecode-gateway`](https://github.com/veecode-gateway) org, one repo per plugin, keeping their link to upstream:

- **Branches:** the default branch mirrors upstream untouched; a `veecode` branch carries our patches on top. `git diff upstream/<default>..veecode` is always the full list of our changes.
- **Commits:** our patches use the `fix(apip):` / `feat(apip):` prefixes.
- **Tags:** `v<upstream-version>-veecode.<N>` on the `veecode` branch (for example `v1.4.0-veecode.1`). Upstreams without versions use the rockspec version.
- **Upstream first:** fixes are proposed upstream when upstream is alive.

Third-party Lua **dependencies** that are actively maintained (`lua-resty-openidc`, `lua-resty-jwt`) are **not forked**: they are referenced from upstream and pinned by tag and SHA. A dependency is forked only if its upstream goes inactive or disappears.

## Tracking upstream

The roadmap records, for each component, the upstream head we last reviewed. To refresh a fork:

```bash
git remote add upstream https://github.com/<owner>/<repo>.git   # once
git fetch upstream
git rev-list --left-right --count upstream/<default>...veecode  # behind  ahead
git log --oneline veecode..upstream/<default>                   # what we have not reviewed
```

For unforked dependencies, compare the pinned tag with the latest upstream tag and read its changelog, with security fixes first.

## Compatibility and testing

A tag claims that its set works on specific APIP versions; [CHANGELOG.md](CHANGELOG.md) lists them per tag. Planned checks before a tag (not built yet):

- **Per plugin**, in each fork: unit and regression tests (for example, the `mtls-acl` plugin-priority ordering).
- **Per set**, in this repo: install the whole `plugins.lock` on the target `veecode/kong` image the same way docker-kong does, start Kong with every plugin enabled, and smoke-test each one.

When an APIP release changes Kong's own Lua dependencies (for example `lua-resty-session` or `lua-resty-openssl`), the current set is validated here against the candidate image before that release ships.

## Releasing a set

1. Update `plugins.lock` (every line with tag **and** SHA).
2. Run the set checks against the target APIP image(s).
3. Add a `CHANGELOG.md` entry: components changed, APIP versions tested.
4. Tag `vMAJOR.MINOR.PATCH` and push the tag. Bump **major** when a plugin is removed or a plugin's configuration changes incompatibly, **minor** when a plugin is added, **patch** for fixes and dependency bumps.
5. apip-parent picks up the tag in its next release plan.

## License

Apache License 2.0 — see [LICENSE](LICENSE) and [NOTICE](NOTICE). Each pinned plugin and dependency keeps its own license.
