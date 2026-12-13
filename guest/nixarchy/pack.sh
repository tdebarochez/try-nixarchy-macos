#!/usr/bin/env bash
# Builds the image and packages it as a guest directory for run-qemu-gpu.sh,
# plus the parts to attach to a GitHub release.
# Runs on aarch64-linux with Nix (a NixOS VM on the Mac works).
#
#   guest/nixarchy/pack.sh [OUT_DIR]      default: dist
set -euo pipefail

flake=$(cd "$(dirname "$0")" && pwd)
out=${1:-dist}
name=nixarchy-aarch64
mkdir -p "$out"

img="$(nix build "$flake#image" --no-link --print-out-paths)/nixos.img"
cfg="$flake#nixosConfigurations.nixarchy.config"
omarchy=$(nix eval --raw "$cfg.programs.nixarchy.package.version")
kernel=$(nix eval --raw "$cfg.boot.kernelPackages.kernel.version")

disk_bytes=$(stat -c %s "$img")
disk_sha=$(sha256sum "$img" | cut -d' ' -f1)
nix shell nixpkgs#zstd -c zstd -19 -T0 -q -f "$img" -o "$out/$name.img.zst"
zst_sha=$(sha256sum "$out/$name.img.zst" | cut -d' ' -f1)

# GitHub release assets are capped at 2 GiB. The parts are 1 GiB, named and
# sized as scripts/split-factory-image.py names and sizes them.
(
  cd "$out"
  rm -f "$name.img.zst".[0-9][0-9][0-9]
  split -b 1073741824 --numeric-suffixes=1 -a 3 "$name.img.zst" "$name.img.zst."
  sha256sum "$name.img.zst".[0-9][0-9][0-9] > parts.sha256
)

# run-qemu-gpu.sh and QEMUGPULauncher read kind, format, boot, compressed.*
# and disk.*. The other fields mirror guest/factory/build-image.sh.
jq -n \
  --arg built "$(date -u +%Y-%m-%dT%H:%M:%SZ)" --arg omarchy "$omarchy" --arg kernel "$kernel" \
  --arg image "$name.img" --argjson bytes "$disk_bytes" --arg sha "$disk_sha" \
  --arg compressed "$name.img.zst" --arg csha "$zst_sha" \
  '{
    format: 1,
    kind: "upstream-shell-factory",
    platform: "aarch64",
    channel: "nixarchy-release",
    built: $built,
    omarchy: $omarchy,
    kernel: $kernel,
    boot: "uefi-limine",
    disk: { path: $image, bytes: $bytes, sha256: $sha },
    compressed: { path: $compressed, sha256: $csha }
  }' > "$out/factory.json"

echo "Guest directory: $out (factory.json + $name.img.zst)"
echo "Release assets:  $out/factory.json $out/parts.sha256 $out/$name.img.zst.0*"
