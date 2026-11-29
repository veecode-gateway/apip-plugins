# PDR-0001: Plugin Decision Records

- **Status:** Accepted (2026-11-29)
- **Date:** 2026-11-29
- **Deciders:** VeeCode APIP team

## Context

apip-parent records its decisions as ADRs. The first draft of [ADR-0011](https://github.com/veecode-gateway/apip-parent/blob/main/docs/adr/0011-apip-plugins-luarocks-distribution.md) also decided how plugin forks are named, how the bundle is built, and how it is published. Those are plugin concerns: they change with every plugin, and apip-parent should not have to follow them. Writing them as more apip-parent ADRs would pull plugin complexity back into apip-parent, and numbering them in this repo as ADRs would collide with apip-parent's numbers.

## Decision

1. **Plugin decisions are PDRs (Plugin Decision Records)** in this repo, under `docs/pdr/`, named `NNNN-short-slug.md` and cited as `PDR-NNNN`. Numbers are never reused.
2. **Same format as apip-parent ADRs:** a header with Status, Date and Deciders, then Context, Decision, Consequences, Alternatives Considered and References. Status is `Proposed`, `Accepted`, `Superseded by PDR-NNNN` or `Rejected`. [`README.md`](README.md) indexes them.
3. **What needs a PDR:** anything that applies to all plugins or to the bundle: naming, versioning, repo layout, testing, publishing, compatibility policy, changelogs, and the decision to include or drop a plugin when the reasoning is more than a roadmap line. A decision about one plugin's code stays in that plugin's repo.
4. **Boundary with apip-parent:** a PDR may refine anything behind the `apip-plugins` version pin, but must not contradict ADR-0011. If a plugin decision needs apip-parent to change (how the image installs the bundle, what the SBOM covers), it becomes an ADR in apip-parent, not a PDR.
5. **Citing ADRs:** PDRs cite apip-parent ADRs by full link (`apip-parent ADR-0011`), so an ADR number is never read as a PDR number.

## Consequences

- apip-parent's ADRs stay few and stable; plugin practice can change here without touching apip-parent.
- Two decision logs exist. The README of each points to the other, and ADR-0011 is the only bridge.

## Alternatives Considered

- **ADRs in this repo.** Same format, but `ADR-0001` here and `ADR-0001` in apip-parent would mean different things. Rejected.
- **Plugin decisions in apip-parent ADRs.** Rejected: it is what this PDR exists to avoid.
- **README sections only.** Fine for how-to, but loses the context and the alternatives behind each decision. Rejected for decisions; the README keeps the how-to.

## References

- [apip-parent ADR-0011](https://github.com/veecode-gateway/apip-parent/blob/main/docs/adr/0011-apip-plugins-luarocks-distribution.md): the bundle contract
