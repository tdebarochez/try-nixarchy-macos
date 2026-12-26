# Nixarchy image

This directory builds an aarch64 [Nixarchy](https://github.com/olafkfreund/nixarchy) disk that the launcher boots like the Omarchy factory: same `factory.json` format, same UEFI and Limine boot.

| Path | Contents |
| --- | --- |
| `flake.nix`, `flake.lock` | Nixpkgs, Home Manager and Nixarchy's `release` branch, pinned |
| `factory.nix` | The machine: Limine on the removable EFI path, a growable ext4 root, PipeWire, Nixarchy's first-boot wizard, and the raw disk image |
| `hosts/nixarchy/account.nix` | The account the machine is built for: empty in the image, written by the wizard |
| `pack.sh` | Builds the image, then writes the guest directory and the release parts |
| `release.json` | The image release the app ships: its `image-v*` tag and the digests of its `factory.json` and `parts.sha256` |
| `fetch.sh` | Downloads that release into `dist/guest` and checks every file against the pin (`make guest`) |

## Build

CI builds it: the [`nixarchy-image`](../../.github/workflows/nixarchy-image.yml) workflow runs on a GitHub arm64 runner.

- A manual run (`gh workflow run nixarchy-image.yml`) uploads the files as workflow artifacts.
- An `image-vMAJOR.MINOR.PATCH` tag, for example `image-v1.1.0`, publishes them as a release of this repository. The workflow refuses any other `image-v*` tag before it builds. [Ship a new image](#ship-a-new-image) says when each part goes up. The release stays a draft until every part is uploaded, and the workflow does not mark it latest. GitHub still serves it as the latest release while the repository has no app release; the app's update check refuses it, because app releases have `v*` tags.

A warm build takes about 70 minutes. Without the `CACHIX_AUTH_TOKEN` secret, nothing is pulled from or pushed to the `try-nixarchy` Cachix cache, and the build compiles Hyprland from source for hours.

On any aarch64-linux machine with Nix, such as a NixOS VM on the Mac:

```sh
guest/nixarchy/pack.sh dist/nixarchy
```

## Ship a new image

1. Push an `image-vMAJOR.MINOR.PATCH` tag; the workflow publishes the release.
2. Pin it in `release.json`: the tag, then `shasum -a 256` of the release's `factory.json` and `parts.sha256`. `fetch.sh` refuses a tag in another format.
3. Run `make app && make e2e`.

Image tags follow [semantic versioning](https://semver.org), without pre-release or build suffixes:

| Part | Goes up when |
| --- | --- |
| MAJOR | An existing VM cannot keep working with the new image, for example after a change to the disk layout or the boot |
| MINOR | The image gains a new behaviour, such as the first-boot wizard |
| PATCH | The image has a fix, or a package bump with no visible change |

The `image-v1` tag is older than this rule and stays as history.

## Output

| File | Contents |
| --- | --- |
| `factory.json` | The manifest `run-qemu-gpu.sh` reads: `kind`, `format`, `boot: uefi-limine`, `disk.*` and `compressed.*` |
| `nixarchy-aarch64.img.zst` | The compressed raw disk; with `factory.json`, a guest directory |
| `nixarchy-aarch64.img.zst.001`… | 1 GiB parts of it, named like `scripts/split-factory-image.py` names them |
| `parts.sha256` | The parts' digests |

## Check

The [`nixarchy`](../../.github/workflows/nixarchy.yml) workflow runs on every change to this directory. It evaluates the image without building it and runs ShellCheck on `pack.sh` and `fetch.sh`. `make test` runs `fetch.sh` against a release served on loopback, and the tag check of both `fetch.sh` and the `nixarchy-image` workflow (`tests/nixarchy-fetch.test.sh`). Locally, from the repository root:

```sh
nix --extra-experimental-features 'nix-command flakes' eval --raw ./guest/nixarchy#packages.aarch64-linux.image.drvPath
```

Nix reads a flake from Git, so new files must be added to the index before they are evaluated.

## First boot

The image ships no account. Nixarchy's first-boot wizard (`programs.nixarchy.firstboot`) takes tty1 and holds the display manager back. It asks for a keyboard, a user name, a password, a hostname and a time zone. Then it does these steps:

1. It copies this flake to `/etc/nixos` and renames `hosts/nixarchy` to the hostname.
2. It writes the answers to `account.nix` and the password's hash to `/var/lib/nixarchy/password.hash`.
3. It runs `nixos-rebuild switch --offline` for that host, which creates the account as uid 1000.
4. It writes `/var/lib/nixarchy/provisioned`, so the wizard never runs again, and starts the login screen.

The switch has no network. The image therefore carries every flake input, and the inputs of every derivation that changes with the account. `factory.nix` finds those derivations by evaluating the same machine for a stand-in account, with another keyboard and time zone. The switch cannot build an initrd, so nothing in the initrd may depend on the answers. The hostname stays out of the configuration, and the initrd keeps the `us` keymap whatever keyboard the person picks.

The journal is also forwarded to the virtio console, the Mac's `console.log`. `tests/e2e/nixarchy.sh` reads it there.

## Limits

- The guest has no Mac integrations yet: the `try-omarchy` package is for pacman.- A change here reaches the app only through a new release and its pin.
