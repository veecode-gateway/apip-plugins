#!/bin/bash
# Runs in the builder stage. Installs the bundle from /candidate and applies
# the install guards of ADR-0011 and PDR-0004. Writes the Kong plugin names in
# the set to /apip-plugins.txt.
#
# /candidate holds either a VERSION file naming a published version, or a
# rockspec plus apip-plugins/, a copy of this repo. A rockspec is installed
# with `luarocks build` from a git repo made of that copy, so luarocks fetches
# and lays out the source exactly as it does for a published rock.
#
# Compares with bash and comm only: the image has no diff.

set -euo pipefail
export LC_ALL=C

candidate="$1"
rocks_dir=/usr/local/lib/luarocks/rocks-5.1
rocks() { luarocks list --porcelain --tree system | cut -f1,2 | sort; }

rocks >/tmp/rocks-before

if [[ -f "$candidate/VERSION" ]]; then
  luarocks install --tree system apip-plugins "$(cat "$candidate/VERSION")"
else
  spec=$(ls "$candidate"/*.rockspec)
  repo="$candidate/apip-plugins"
  git -C "$repo" init -q -b main
  git -C "$repo" add -A
  git -C "$repo" -c user.name=smoke -c user.email=smoke@localhost commit -q -m candidate
  tag=$(sed -nE 's/^ *tag = "([^"]+)".*/\1/p' "$spec")
  [[ -z "$tag" ]] || git -C "$repo" tag "$tag"
  sed -i -E "s|^( *url = )\"git\+https://github.com/veecode-gateway/apip-plugins.git\"|\1\"git+file://$repo\"|" "$spec"
  grep -q "git+file://$repo" "$spec" || { echo "could not point $spec at the local copy" >&2; exit 1; }
  luarocks build --tree system "$spec"
fi

rocks >/tmp/rocks-after

fail=0

# A rock Kong ships must keep exactly its versions: no replacement, no second copy.
cut -f1 /tmp/rocks-before | sort -u >/tmp/kong-rock-names
join -t $'\t' /tmp/kong-rock-names /tmp/rocks-after >/tmp/kong-rocks-after
if [[ "$(cat /tmp/rocks-before)" != "$(cat /tmp/kong-rocks-after)" ]]; then
  echo "GUARD: the bundle changed rocks Kong already ships (before, then after):" >&2
  comm -3 /tmp/rocks-before /tmp/kong-rocks-after >&2
  fail=1
fi

# The meta-rock is only its pins: it must not install this repo's files.
extra=$(find "$rocks_dir/apip-plugins" -type f ! -name '*.rockspec' ! -name rock_manifest)
if [[ -n "$extra" ]]; then
  echo "GUARD: the apip-plugins rock installs files besides its rockspec:" >&2
  echo "$extra" >&2
  fail=1
fi

: >/apip-plugins.txt
for rock in $(comm -13 /tmp/rocks-before /tmp/rocks-after | cut -f1 | grep '^apip-plugin-' || true); do
  name="${rock#apip-plugin-}"
  echo "$name" >>/apip-plugins.txt
  bad=$(luarocks show --tree system --modules "$rock" | grep -v "^kong\.plugins\.${name}\." || true)
  if [[ -n "$bad" ]]; then
    echo "GUARD: $rock installs modules outside kong.plugins.$name.*:" >&2
    echo "$bad" >&2
    fail=1
  fi
done

echo "rocks added by the bundle:"
comm -13 /tmp/rocks-before /tmp/rocks-after
echo "plugins in the set: $(tr '\n' ' ' </apip-plugins.txt)"
exit "$fail"
