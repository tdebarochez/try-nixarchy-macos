#!/usr/bin/env bash
# Downloads the Nixarchy image release that release.json pins into a guest
# directory for macos/build-app.sh: factory.json, the compressed disk, and the
# packages.txt and SHA256SUMS the app bundles. Every file is checked against
# the pin before it is used; nothing is replaced until all of them match.
#
#   guest/nixarchy/fetch.sh [--pin FILE] [--base-url URL] OUT_DIR
set -euo pipefail

fail() {
  echo "fetch: $*" >&2
  exit 1
}

pin="$(cd "$(dirname "$0")" && pwd -P)/release.json"
base_url=""
while (($#)); do
  case $1 in
    --pin) pin=${2:?}; shift 2 ;;
    --base-url) base_url=${2:?}; shift 2 ;;
    -*) fail "unknown option: $1" ;;
    *) break ;;
  esac
done
(($# == 1)) || fail "usage: fetch.sh [--pin FILE] [--base-url URL] OUT_DIR"
out=${1%/}
[[ -n $out && $out != . && $out != .. ]] || fail "OUT_DIR must name a directory to replace"

json() { /usr/bin/plutil -extract "$2" raw -o - "$1" 2>/dev/null; }
sha() { /usr/bin/shasum -a 256 "$1" | cut -d' ' -f1; }

tag=$(json "$pin" tag) || fail "cannot read $pin"
factory_sha=$(json "$pin" factorySha256) || factory_sha=""
parts_sha=$(json "$pin" partsSha256) || parts_sha=""
[[ $tag =~ ^image-v(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$ ]] ||
  fail "$pin pins the tag '$tag', which is not image-vMAJOR.MINOR.PATCH; see guest/nixarchy/README.md"
[[ $factory_sha =~ ^[0-9a-f]{64}$ && $parts_sha =~ ^[0-9a-f]{64}$ ]] ||
  fail "$pin pins no digests for $tag; see guest/nixarchy/README.md"
base_url=${base_url:-"https://github.com/tdebarochez/try-nixarchy-macos/releases/download/$tag/"}
[[ $base_url == */ ]] || fail "the base URL must end in /"

if [[ -f $out/factory.json && $(sha "$out/factory.json") == "$factory_sha" ]] &&
  (cd "$out" && /usr/bin/shasum -a 256 -s -c SHA256SUMS 2>/dev/null); then
  echo "[nixarchy] $tag is up to date in $out"
  exit 0
fi

work="$out.fetch"
rm -rf "$work"
mkdir -p "$work"
trap 'rm -rf "$work"' EXIT
get() {
  curl -fsSL --retry 3 --proto '=https,http' -o "$2" "$base_url$1" ||
    fail "could not download $1 from $base_url"
}

echo "[nixarchy] Downloading $tag from $base_url"
get factory.json "$work/factory.json"
[[ $(sha "$work/factory.json") == "$factory_sha" ]] || fail "factory.json does not match the pin for $tag"
get parts.sha256 "$work/parts.sha256"
[[ $(sha "$work/parts.sha256") == "$parts_sha" ]] || fail "parts.sha256 does not match the pin for $tag"

compressed=$(json "$work/factory.json" compressed.path) || compressed=""
compressed_sha=$(json "$work/factory.json" compressed.sha256) || compressed_sha=""
version=$(json "$work/factory.json" omarchy) || version=""
[[ $compressed =~ ^[A-Za-z0-9._-]+\.img\.zst$ && $compressed_sha =~ ^[0-9a-f]{64}$ && -n $version ]] ||
  fail "factory.json is invalid"

count=0
: >"$work/$compressed"
while read -r digest name; do
  printf -v expected '%s.%03d' "$compressed" $((++count))
  [[ $digest =~ ^[0-9a-f]{64}$ && $name == "$expected" ]] || fail "parts.sha256 line $count is invalid"
  echo "[nixarchy] $name"
  get "$name" "$work/part"
  [[ $(sha "$work/part") == "$digest" ]] || fail "$name does not match parts.sha256"
  cat "$work/part" >>"$work/$compressed"
  rm "$work/part"
done <"$work/parts.sha256"
((count > 0)) || fail "parts.sha256 lists no parts"
[[ $(sha "$work/$compressed") == "$compressed_sha" ]] || fail "the joined parts do not match factory.json"

rm "$work/parts.sha256"
printf 'nixarchy %s\n' "$version" >"$work/packages.txt"
(cd "$work" && /usr/bin/shasum -a 256 "$compressed" factory.json packages.txt >SHA256SUMS)
rm -rf "$out"
mv "$work" "$out"
trap - EXIT
echo "[nixarchy] $tag is in $out"
