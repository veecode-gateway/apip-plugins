#!/bin/bash
# Runs in the builder stage. Installs the bundle from /candidate (a rockspec,
# or a VERSION file naming a published version) and applies the install guards
# of ADR-0011 and PDR-0004. Writes the Kong plugin names in the set to
# /apip-plugins.txt.

set -euo pipefail

candidate="$1"
list() { luarocks list --porcelain --tree system | cut -f1,2 | sort; }

list >/tmp/before
if [[ -f "$candidate/VERSION" ]]; then
  luarocks install --tree system apip-plugins "$(cat "$candidate/VERSION")"
else
  cd "$candidate"
  luarocks make --tree system ./*.rockspec
fi
list >/tmp/after

fail=0

# A rock Kong ships must keep exactly its versions: no replacement, no second copy.
cut -f1 /tmp/before | sort -u >/tmp/before-names
changed=$(join -t $'\t' /tmp/before-names <(sort /tmp/after) | diff /tmp/before - || true)
if [[ -n "$changed" ]]; then
  echo "GUARD: the bundle changed rocks Kong already ships:" >&2
  echo "$changed" >&2
  fail=1
fi

: >/apip-plugins.txt
for rock in $(comm -13 /tmp/before /tmp/after | cut -f1 | grep '^apip-plugin-' || true); do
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
comm -13 /tmp/before /tmp/after
echo "plugins in the set: $(tr '\n' ' ' </apip-plugins.txt)"
exit "$fail"
