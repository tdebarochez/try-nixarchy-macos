# Nixarchy image

This directory builds an aarch64 [Nixarchy](https://github.com/olafkfreund/nixarchy) disk that the launcher boots like the Omarchy factory: same `factory.json` format, same UEFI and Limine boot.

| Path | Contents |
| --- | --- |
| `flake.nix`, `flake.lock` | Nixpkgs, Home Manager and Nixarchy's `release` branch, pinned |
| `factory.nix` | The machine: Limine on the removable EFI path, a growable ext4 root, PipeWire, the `nixarchy` user, and the raw disk image |
| `pack.sh` | Builds the image, then writes the guest directory and the release parts |

## Build

CI builds it: the [`nixarchy-image`](../../.github/workflows/nixarchy-image.yml) workflow runs on a GitHub arm64 runner.

- A manual run (`gh workflow run nixarchy-image.yml`) uploads the files as workflow artifacts.
- An `image-v*` tag publishes them as a release of this repository. The release stays a draft until every part is uploaded, and it is never marked latest, so the app's update check ignores it. App releases keep their `v*` tags.

A warm build takes about 70 minutes. Without the `CACHIX_AUTH_TOKEN` secret, nothing is pulled from or pushed to the `try-nixarchy` Cachix cache, and the build compiles Hyprland from source for hours.

On any aarch64-linux machine with Nix, such as a NixOS VM on the Mac:

```sh
guest/nixarchy/pack.sh dist/nixarchy
```

## Output

| File | Contents |
| --- | --- |
| `factory.json` | The manifest `run-qemu-gpu.sh` reads: `kind`, `format`, `boot: uefi-limine`, `disk.*` and `compressed.*` |
| `nixarchy-aarch64.img.zst` | The compressed raw disk; with `factory.json`, a guest directory |
| `nixarchy-aarch64.img.zst.001`… | 1 GiB parts of it, named like `scripts/split-factory-image.py` names them |
| `parts.sha256` | The parts' digests |

## Check

The [`nixarchy`](../../.github/workflows/nixarchy.yml) workflow runs on every change to this directory. It evaluates the image without building it and runs ShellCheck on `pack.sh`. Locally, from the repository root:

```sh
nix --extra-experimental-features 'nix-command flakes' eval --raw ./guest/nixarchy#packages.aarch64-linux.image.drvPath
```

Nix reads a flake from Git, so new files must be added to the index before they are evaluated.

## Limits

- The guest has no Mac integrations yet: the `try-omarchy` package is for pacman.
- The user is `nixarchy` with the password `nixarchy`. Change it with `passwd` after the first login.
- The build cache (`scripts/build-cache.py`) ignores this directory, so a change here does not rebuild the Omarchy factory.
