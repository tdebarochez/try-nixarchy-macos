# Try Nixarchy

This fork runs [Nixarchy](https://github.com/olafkfreund/nixarchy) instead of Omarchy. The app, its runtime and the launcher are upstream's; the guest and where it comes from differ. The rest of `docs/` is upstream's and still says Omarchy.

## The guest

- `guest/nixarchy` builds the disk with Nix, in CI ([its README](../../guest/nixarchy/README.md)). An `image-v*` tag, in the format `image-vMAJOR.MINOR.PATCH`, publishes it as a release of this repository, in 1 GiB parts.
- `guest/nixarchy/release.json` pins one image release: its tag and the digests of its `factory.json` and `parts.sha256`.
- `make guest` runs `guest/nixarchy/fetch.sh`. It downloads the pinned release, checks every file against the pin and joins the parts into `dist/guest`. It needs neither Docker nor the Arch build.
- A development app carries the image. A release app carries `download.json` and downloads the parts from the image release on first start, checking each one, as upstream's app does from its own release.
- App releases (`v*`) no longer attach the parts: `scripts/release.py` checks that the app's parts point at the pinned image release.

## What differs from upstream

- **No guest package.** The `try-omarchy` package is for pacman, so the app carries none, and the guest reports no versions. The Mac bridges start, and nothing in the guest answers them yet.
- **The guest's name.** The app names the guest through one constant, `GuestSystem.name` (`macos/Sources/TryOmarchyKitClient/GuestSystem.swift`). The launcher names it after the factory: a `factory.json` whose `channel` starts with `nixarchy-` is Nixarchy.
- **One system per VM.** `vm.json` records the system a VM was made from. The launcher refuses to boot a VM made from another system and asks for a reset. A VM from before this record is Omarchy.
- **CI runners.** The fork's macOS jobs run on GitHub's runners, not upstream's Namespace runners, so they have no macOS 27. On `macos-26` they use Xcode 26.6: the AddressSanitizer of Xcode 26.0 and 26.1.1 deadlocks while it starts on that runner's macOS 26.7, so `macos/Tests/test-hda-recovery.py` never finished. `.github/scripts/watchdog.sh` stops `make test` after 15 minutes and names the processes still running.
- **End to end.** `make e2e` runs `tests/e2e/nixarchy.sh`: first boot to the Nixarchy login on the VM console, a shutdown the way the app quits, and a second boot of the same disk. Upstream's `tests/e2e/run.sh` needs the guest package and an SSH key, so it stays for an Omarchy guest.
