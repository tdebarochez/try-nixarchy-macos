# A generic nixarchy machine for the Try Omarchy launcher (QEMU + HVF + edk2
# on Apple Silicon), and the raw disk image of it.
{ config, lib, pkgs, modulesPath, inputs, ... }:

let
  user = "nixarchy";
in
{
  imports = [ (modulesPath + "/profiles/qemu-guest.nix") ];

  nixpkgs.hostPlatform = "aarch64-linux";
  system.stateVersion = "26.11";

  # --- boot -----------------------------------------------------------------
  # The launcher only accepts `boot: uefi-limine` factories. edk2 has no
  # persistent EFI variables at image-build time, so limine goes to the
  # removable path (EFI/BOOT/BOOTAA64.EFI), which the firmware finds alone.
  boot.loader.limine = {
    enable = true;
    efiSupport = true;
    efiInstallAsRemovable = true;
  };
  boot.loader.efi.canTouchEfiVariables = false;
  # Kernel (linuxPackages_latest), initrd modules, SDDM on Wayland, allowUnfree
  # and flakes all come from nixarchy and qemu-guest.

  # Labels set by make-disk-image; the root grows to the disk the launcher gives.
  fileSystems."/" = {
    device = "/dev/disk/by-label/nixos";
    fsType = "ext4";
    autoResize = true;
  };
  fileSystems."/boot" = {
    device = "/dev/disk/by-label/ESP";
    fsType = "vfat";
    options = [ "fmask=0077" "dmask=0077" ];
  };
  boot.growPartition = true;
  # No swap partition: nixarchy's zram is enough.

  # A VM has no physical hardware to load firmware into: linux-firmware is
  # 0.9 GB of the image for nothing. nixarchy turns it on, hence mkForce.
  hardware.enableRedistributableFirmware = lib.mkForce false;

  # --- system ---------------------------------------------------------------
  networking.hostName = "nixarchy";
  networking.networkmanager.enable = true;
  time.timeZone = "UTC";
  i18n.defaultLocale = "en_US.UTF-8";
  services.xserver.xkb.layout = "us";
  console.useXkbConfig = true;

  # A VM has no physical power button: QEMU presses it only when the Mac app
  # shuts the VM down (quitting, Restart). nixarchy ignores the key so its power
  # menu can answer it (mkDefault), which left the app to kill the VM after 60 s.
  # The try-omarchy package overrides Omarchy the same way.
  services.logind.settings.Login.HandlePowerKey = "poweroff";

  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    pulse.enable = true;
  };

  # ponytail: a fixed test password, changed with `passwd` after the first
  # login. A first-boot setup screen (like Omarchy's) replaces it before this
  # image is offered to anyone who would not read the README.
  users.users.${user} = {
    isNormalUser = true;
    extraGroups = [ "networkmanager" "wheel" ];
    initialPassword = "nixarchy";
  };

  # --- nixarchy -------------------------------------------------------------
  programs.nixarchy.enable = true;
  programs.nixarchy.user = user;

  home-manager.useGlobalPkgs = true;
  home-manager.useUserPackages = true;
  home-manager.extraSpecialArgs = { inherit inputs; };
  home-manager.users.${user} = {
    imports = [ inputs.nixarchy.homeManagerModules.nixarchy ];
    programs.nixarchy.enable = true;
    home.stateVersion = "26.11";
  };

  # --- the image ------------------------------------------------------------
  system.build.factoryImage = import "${modulesPath}/../lib/make-disk-image.nix" {
    inherit config lib pkgs;
    format = "raw";
    partitionTableType = "efi";
    diskSize = "auto";
    additionalSpace = "2G";
    bootSize = "512M";
    copyChannel = false;
  };
}
