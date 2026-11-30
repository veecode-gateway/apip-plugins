#!/bin/bash
# Runs in the `base` stage of docker-kong's Dockerfile.plugins.rhel10. Installs
# the bundle from /candidate with docker-kong's own apip-plugins-install, which
# applies the ADR-0011 install guards and exports the added files to /out, as
# the APIP image build does. Then applies the PDR-0004 and PDR-0007 guards and
# writes the Kong plugin names in the set to /apip-plugins.txt and the bundle
# version to /apip-plugins.version.
#
# /candidate holds either a VERSION file naming a published version, or a
# rockspec plus apip-plugins/, a copy of this repo. A rockspec is served from a
# local rocks server and points at a git repo made of that copy, so
# `luarocks install apip-plugins <version>` fetches and lays out the source
# exactly as it does for a published rock.

set -euo pipefail
export LC_ALL=C

candidate="$1"
rocks_dir=/usr/local/lib/luarocks/rocks-5.1

if [[ -f "$candidate/VERSION" ]]; then
  version=$(cat "$candidate/VERSION")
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
  version=$(sed -nE 's/^version = "([^"]+)".*/\1/p' "$spec")

  # Written by hand: the luarocks-admin the Kong RPM ships does not run.
  server="$candidate/server"
  mkdir "$server"
  cp "$spec" "$server/"
  echo "commands = {} modules = {} repository = { [\"apip-plugins\"] = { [\"$version\"] = { { arch = \"rockspec\" } } } }" \
    | tee "$server/manifest" >"$server/manifest-5.1"
  echo "rocks_servers = { \"file://$server\", \"https://luarocks.org\" }" >"$candidate/luarocks-config.lua"
  export LUAROCKS_CONFIG="$candidate/luarocks-config.lua"
fi

apip-plugins-install "$version" /out
echo "$version" >/apip-plugins.version

fail=0

# The meta-rock is only its pins: it must not install this repo's files.
extra=$(find "$rocks_dir/apip-plugins" -type f ! -name '*.rockspec' ! -name rock_manifest)
if [[ -n "$extra" ]]; then
  echo "GUARD: the apip-plugins rock installs files besides its rockspec:" >&2
  echo "$extra" >&2
  fail=1
fi

# A plugin rock installs Kong plugins named apip-<base> (PDR-0002) and nothing
# else. One rock may hold several coupled plugins (PDR-0007), so the plugin
# names come from its handler modules, not from the rock name.
: >/apip-plugins.txt
for rock in $(ls "/out$rocks_dir" | grep '^apip-plugin-' || true); do
  modules=$(luarocks show --tree system --modules "$rock")
  bad=$(grep -vE '^kong\.plugins\.apip-[^.]+\.' <<<"$modules" || true)
  if [[ -n "$bad" ]]; then
    echo "GUARD: $rock installs modules outside kong.plugins.apip-<base>.*:" >&2
    echo "$bad" >&2
    fail=1
  fi
  names=$(sed -nE 's/^kong\.plugins\.([^.]+)\.handler$/\1/p' <<<"$modules")
  if [[ -z "$names" ]]; then
    echo "GUARD: $rock installs no kong.plugins.<name>.handler module" >&2
    fail=1
  fi
  for dir in $(sed -nE 's/^kong\.plugins\.([^.]+)\..*/\1/p' <<<"$modules" | sort -u); do
    grep -qx "$dir" <<<"$names" || { echo "GUARD: $rock installs kong.plugins.$dir.* without a handler" >&2; fail=1; }
  done
  [[ -z "$names" ]] || echo "$names" >>/apip-plugins.txt
done
sort -u -o /apip-plugins.txt /apip-plugins.txt

echo "plugins in the set: $(tr '\n' ' ' </apip-plugins.txt)"
exit "$fail"
