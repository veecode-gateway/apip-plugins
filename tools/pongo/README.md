# Pongo adapter

Runs [Pongo](https://github.com/Kong/kong-pongo) against `veecode/kong`, the regular APIP image, as [PDR-0005](../../docs/pdr/0005-plugin-testing.md) decides. Plain Pongo cannot: its version list ends at Kong 3.9.2, and its test image installs packages with `apt` while `veecode/kong` is RHEL 10.

## Use

From a plugin repo, run `apip-pongo` exactly as you would run `pongo`:

```bash
cd plugins/apip-plugin-<name>
../../tools/pongo/apip-pongo run      # busted specs, postgres and off strategies
../../tools/pongo/apip-pongo lint     # luacheck
../../tools/pongo/apip-pongo shell    # a shell in the test container
../../tools/pongo/apip-pongo down     # stop the dependency containers
```

Needs Docker, Git and Bash. The first run builds the test image; later runs reuse it until `APIP_VERSION` changes.

## What it does

Each run, `apip-pongo`:

1. clones Pongo at the pinned commit into `.cache/` (gitignored), once;
2. adds a Kong `3.10.0` version entry to that checkout: `bin/`, `spec/` and `Makefile` from [`veecode-gateway/kong`](https://github.com/veecode-gateway/kong) at tag `v<APIP version>`, and `3.10.0` in Pongo's version list;
3. removes the cached test image if it was built from a different APIP version (Pongo names the test image `kong-pongo-<pongo version>:3.10.0` for every APIP release, and the adapter labels it with `apip.version`);
4. runs Pongo with `KONG_IMAGE=veecode/kong:<APIP version>` and `PONGO_DOCKER_FILE=Dockerfile.rhel`.

`Dockerfile.rhel` is Pongo's `assets/Dockerfile` with `microdnf` and RHEL package names in place of `apt`; its header lists every difference.

## Settings

| Setting | Where | Current | Changes when |
| --- | --- | --- | --- |
| APIP version | [`tools/apip-version`](../apip-version), shared with the [bundle smoke test](../smoke/README.md) | `3.10.0-veecode.12` | Every APIP release (PDR-0005, decision 3) |
| `PONGO_COMMIT` | top of `apip-pongo` | `19b7101` (Pongo 2.30.0) | We choose to move Pongo |

To try a candidate image without editing the file, set `APIP_VERSION` in the environment:

```bash
APIP_VERSION=3.10.0-veecode.13 ../../tools/pongo/apip-pongo run
```

The image `veecode/kong:<version>` and the kong tag `v<version>` must both exist.

## Bumping Pongo

1. Diff upstream `assets/Dockerfile` between the old and new commit and port the changes to `Dockerfile.rhel`.
2. Check that `assets/install-*.sh` and `pongo.sh` gained no new `apt` or Debian-only steps.
3. Update `PONGO_COMMIT` and the version in the `Dockerfile.rhel` header, then run the template plugin ([`Kong/kong-plugin`](https://github.com/Kong/kong-plugin)) through the adapter.

## Limits

- Docker only: the stale-image check calls `docker`, so Podman is untested.
- Pongo's entrypoint expects Debian's CA bundle at `/etc/ssl/certs/ca-certificates.crt`; `Dockerfile.rhel` links it to RHEL's `ca-bundle.crt`.
- `pongo update` would pull a newer Pongo into the cache; don't use it, bump `PONGO_COMMIT` instead.
