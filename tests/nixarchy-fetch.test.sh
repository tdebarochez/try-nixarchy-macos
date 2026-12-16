#!/bin/bash
# guest/nixarchy/fetch.sh against a release served on loopback: it joins the
# pinned parts into a guest directory, and refuses a pin or a part that does
# not match, leaving the previous guest directory as it was.
set -euo pipefail

repo=$(cd "$(dirname "$0")/.." && pwd -P)
fetch="$repo/guest/nixarchy/fetch.sh"
work=$(mktemp -d "${TMPDIR:-/tmp}/nixarchy-fetch-test.XXXXXX")
server=""
cleanup() {
  [[ -z $server ]] || { kill "$server" && wait "$server"; } 2>/dev/null || true
  rm -rf "$work"
}
trap cleanup EXIT

failures=0
check() {
  if "${@:2}" >"$work/out" 2>&1; then echo "ok: $1"; else echo "FAIL: $1"; cat "$work/out"; failures=$((failures + 1)); fi
}
refuses() {
  if "${@:3}" >"$work/out" 2>&1; then echo "FAIL: $1 (it succeeded)"; failures=$((failures + 1))
  elif grep -qF "$2" "$work/out"; then echo "ok: $1"
  else echo "FAIL: $1"; cat "$work/out"; failures=$((failures + 1)); fi
}
sha() { shasum -a 256 "$1" | cut -d' ' -f1; }

release="$work/release"
mkdir -p "$release"
name=nixarchy-aarch64.img.zst
printf 'first part ' >"$release/$name.001"
printf 'second part' >"$release/$name.002"
cat "$release/$name.001" "$release/$name.002" >"$work/$name"
(cd "$release" && shasum -a 256 "$name.001" "$name.002" >parts.sha256)
cat >"$release/factory.json" <<EOF
{"format": 1, "kind": "upstream-shell-factory", "omarchy": "1.2.3", "boot": "uefi-limine",
 "disk": {"path": "nixarchy-aarch64.img", "bytes": 4096, "sha256": "$(printf 'a%.0s' {1..64})"},
 "compressed": {"path": "$name", "sha256": "$(sha "$work/$name")"}}
EOF
pin() {
  printf '{"tag": "%s", "factorySha256": "%s", "partsSha256": "%s"}\n' "${3:-image-v1.1.0}" "$1" "$2" >"$work/release.json"
}
pin "$(sha "$release/factory.json")" "$(sha "$release/parts.sha256")"

port=$(python3 -c 'import socket; s = socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])')
python3 -m http.server --bind 127.0.0.1 --directory "$release" "$port" >/dev/null 2>&1 &
server=$!
for _ in $(seq 1 50); do curl -fs "http://127.0.0.1:$port/factory.json" >/dev/null && break; sleep 0.1; done
url="http://127.0.0.1:$port/"
out="$work/guest"

check "fetches and joins the pinned parts" "$fetch" --pin "$work/release.json" --base-url "$url" "$out"
check "the guest directory holds the joined image" cmp "$work/$name" "$out/$name"
check "SHA256SUMS covers the image, the manifest and the package list" \
  bash -c "cd '$out' && shasum -a 256 -s -c SHA256SUMS && grep -q factory.json SHA256SUMS && [[ \$(cat packages.txt) == 'nixarchy 1.2.3' ]]"
[[ $(LC_ALL=C ls -A "$out" | tr '\n' ' ') == "SHA256SUMS factory.json nixarchy-aarch64.img.zst packages.txt " ]] &&
  echo "ok: nothing else is left in the guest directory" || { echo "FAIL: guest directory: $(ls -A "$out")"; failures=$((failures + 1)); }
check "a current guest directory is not downloaded again" \
  bash -c "'$fetch' --pin '$work/release.json' --base-url http://127.0.0.1:1/ '$out' | grep -q 'is up to date'"

printf 'second parT' >"$release/$name.002"
rm -rf "$out"
refuses "a part that differs by one byte is refused" "$name.002 does not match parts.sha256" \
  "$fetch" --pin "$work/release.json" --base-url "$url" "$out"
[[ ! -e $out && ! -e $out.fetch ]] && echo "ok: a refused fetch leaves nothing behind" ||
  { echo "FAIL: a refused fetch left files"; failures=$((failures + 1)); }

pin "$(sha "$release/factory.json")" "$(printf '0%.0s' {1..64})"
refuses "a parts list that differs from the pin is refused" "parts.sha256 does not match the pin" \
  "$fetch" --pin "$work/release.json" --base-url "$url" "$out"
pin "" ""
refuses "a pin without digests is refused" "pins no digests" \
  "$fetch" --pin "$work/release.json" --base-url "$url" "$out"

# The nixarchy-image workflow's "Check the tag" step, run as the runner runs it.
awk '/^      - / { step = /name: Check the tag$/; body = 0 } step && body { print substr($0, 11) } step && /^        run: \|$/ { body = 1 }' \
  "$repo/.github/workflows/nixarchy-image.yml" >"$work/check-tag.sh"
for tag in image-v1.1.0 image-v0.0.1 image-v10.20.30; do
  check "the workflow accepts $tag" env GITHUB_REF_NAME="$tag" bash -e "$work/check-tag.sh"
  pin "" "" "$tag"
  refuses "fetch.sh accepts $tag, and goes on to the digests" "pins no digests for $tag" \
    "$fetch" --pin "$work/release.json" --base-url "$url" "$out"
done
for tag in image-v1 image-v2 image-v1.1 image-v01.0.0 image-v1.1.0-rc.1 image-v1.1.0.1; do
  refuses "the workflow refuses $tag" "is not image-vMAJOR.MINOR.PATCH" \
    env GITHUB_REF_NAME="$tag" bash -e "$work/check-tag.sh"
  pin "$(sha "$release/factory.json")" "$(sha "$release/parts.sha256")" "$tag"
  refuses "fetch.sh refuses $tag" "is not image-vMAJOR.MINOR.PATCH" \
    "$fetch" --pin "$work/release.json" --base-url "$url" "$out"
done

((failures == 0)) || { echo "$failures check(s) failed"; exit 1; }
