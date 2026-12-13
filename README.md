<p align="center">
  <img src="macos/OmarchyIcon.svg" width="128" height="128" alt="Try Nixarchy logo">
</p>

<h1 align="center">Try Nixarchy</h1>

<h3 align="center">Omarchy inside Apple's Ecosystem.</h3>

Try Nixarchy is a Mac app that runs stock Omarchy in a fast virtual machine deeply integrated with macOS. Use it as your daily driver, or give Omarchy a try and migrate to a native install. Integrations include Apple's universal clipboard, AirPods, Touch ID, the Retina display, Super shortcuts, Mac clipboard, audio, camera, battery, and a shared folder. The official Omarchy Mac image is used, so it behaves and updates like any other Omarchy install.

## Try Nixarchy and Try Omarchy

Try Nixarchy is a fork of [Try Omarchy](https://github.com/omacom/try-omarchy). It keeps the same Mac app, VM runtime and bridges, and replaces the guest: it will boot a Nixarchy image built with Nix instead of the stock Arch-based Omarchy image. Until that image ships ([#2](https://github.com/tdebarochez/try-nixarchy-macos/issues/2), [#3](https://github.com/tdebarochez/try-nixarchy-macos/issues/3)), the VM still runs Omarchy. The two apps install side by side: Try Nixarchy has its own name, bundle ID and VM folder (`~/Library/Application Support/Try Nixarchy`), so it leaves Try Omarchy, its VM and its macOS permissions alone. Bridged networking is the exception: both apps still register the same networking helper, so setting it up or removing it in one app affects the other ([#5](https://github.com/tdebarochez/try-nixarchy-macos/issues/5)). Report problems with Try Nixarchy here, not to omacom.

## Get started

1. Download the latest `.dmg` from [Releases](https://github.com/tdebarochez/try-nixarchy-macos/releases).
2. Drag **Try Nixarchy** to **Applications** and open it.
3. Optionally configure permissions for the full experience.
3. Click **Launch Omarchy**.

The first launch downloads the Omarchy image (about 3 GB). You need an Apple Silicon Mac with macOS 15 or newer and about 15 GB of free space.

<img width="1920" height="1173" alt="Try Nixarchy on a MacBook Pro" src="https://github.com/user-attachments/assets/44f67c59-ba85-4819-8905-71b188bc02fe" />

## How it works

- **Omarchy is stock.** The VM runs the official `aarch64` Omarchy from Omarchy's own repositories. Try Nixarchy adds one package, `try-omarchy`, and changes no file that Omarchy owns.
- **Omarchy updates itself.** Run `omarchy update`, or use **Update → Omarchy**, whenever you like. Each update takes a snapshot of the system first, so you can [roll back](manual/updates-and-data.md#roll-back-an-update) from the boot menu. Your files aren't in the snapshot and stay as they are.
- **The app updates the Mac integrations.** Each app release brings a newer, local `try-omarchy` package, which the VM installs at its next boot.
- **Edge channel for now.** Omarchy publishes for ARM on `edge` only.

## What you get

- Native CPU speed through Apple's Hypervisor framework, and GPU-accelerated graphics
- A full-screen or windowed desktop that follows your display's resolution, scaling and supports the notch
- Command works as Super. Mac keyboard layouts are mapped correctly
- Two-way clipboard for text and images
- Mac audio output and microphone, with live device switching
- The Mac camera, available to Omarchy as a webcam
- The Mac's battery in the Omarchy bar, including detailed information
- One shared Mac folder, under the same name (`~/Work` stays `~/Work`)
- Touch ID for `sudo` and 1Password
- Port forwarding, SSH, bridged networking and USB passthrough (experimental)

**Limitations:**

- Video decoding uses the CPU, so multiple high-resolution playback can stutter.
- Vulkan is not available.
- Nested virtualization is opt-in for now.

## Manual

Settings live in the launcher. Once Omarchy is running, open them with **Setup → Try Omarchy Settings**.

The [manual](manual/README.md) covers what's specific to running Omarchy in Try Nixarchy:

- [Getting started](manual/getting-started.md)
- [Omarchy on a Mac](manual/omarchy-on-a-mac.md)
- [Files, network and devices](manual/files-network-devices.md)
- [Touch ID](manual/touch-id.md)
- [Updates and your data](manual/updates-and-data.md)
- [Troubleshooting](manual/troubleshooting.md)

For Omarchy itself, see [the Omarchy manual](https://learn.omacom.io/2/the-omarchy-manual).

## Help

- **Problems with Try Nixarchy:** see [troubleshooting](manual/troubleshooting.md), or open an [issue](https://github.com/tdebarochez/try-nixarchy-macos/issues).
- **Problems in Omarchy itself:** if it also happens on real hardware, report it to [Omarchy](https://github.com/omacom/omarchy).
- **Security issues:** follow [SECURITY.md](SECURITY.md).

## Power users and contributors

- [Architecture](docs/architecture.md): how the app, QEMU, the image and the guest package fit together.
- [Contributing](CONTRIBUTING.md): principles, building from source, tests and CI.
- [AGENTS.md](AGENTS.md): instructions for coding agents.
- [docs/](docs/README.md): how each part works.

## License

[MIT](LICENSE). Created by [Eduardo Martinez](https://x.com/martiano). Omarchy and bundled components keep their own licenses; see [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md). The Omarchy mark comes from the [official brand kit](https://omarchy.org/brand/) and remains subject to Omarchy's trademark rights.
