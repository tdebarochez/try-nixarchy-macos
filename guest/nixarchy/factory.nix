# A generic nixarchy machine for the Try Omarchy launcher (QEMU + HVF + edk2
# on Apple Silicon), and the raw disk image of it.
{ config, lib, pkgs, modulesPath, inputs, account, extendModules, ... }:

let
  firstboot = config.programs.nixarchy.firstboot;
  # null in the image: Nixarchy's first-boot wizard asks for the account, writes
  # hosts/<hostname>/account.nix and switches to this machine built for it.
  user = account.username or firstboot.placeholderUser;

  # The flake the wizard switches from, as /etc/nixos.
  machineFlake = lib.fileset.toSource {
    root = ./.;
    fileset = lib.fileset.unions [ ./flake.nix ./flake.lock ./factory.nix ./hosts ];
  };

  # The switch runs offline, so the image carries the inputs of every derivation
  # that changes with the account: the same machine evaluated for a stand-in
  # account, as Nixarchy's installer/host.nix does for its own image.
  placeholder = (extendModules {
    modules = [{
      programs.nixarchy.firstboot.placeholderUser = "nixarchy-firstboot";
      time.timeZone = lib.mkForce "Europe/Paris";
      console.keyMap = lib.mkForce "de";
      services.xserver.xkb.layout = lib.mkForce "de";
    }];
  }).config;
  home = placeholder.home-manager.users.nixarchy-firstboot;
  sources = lib.filter lib.isDerivation;
  perUserInputs =
    map (drv: pkgs.writeText "nixarchy-carry-${drv.name}" (builtins.toJSON drv.drvAttrs)) (
      lib.filter (drv: drv ? drvAttrs) (
        [
          placeholder.system.build.toplevel
          placeholder.system.build.etc
          placeholder.system.path
          home.home.activationPackage
          home.home-files
          home.home.path
        ]
        ++ map (unit: unit.unit) (lib.attrValues placeholder.systemd.units)
        ++ map (unit: unit.unit) (lib.attrValues placeholder.systemd.user.units)
        ++ sources (map (file: file.source) (lib.attrValues placeholder.environment.etc))
        ++ sources (map (file: file.source) (lib.attrValues home.home.file))
      )
    );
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
  # The wizard sets the hostname it asks for with hostnamectl, which writes
  # /etc/hostname; a name here would put it in the initrd, and the offline
  # switch cannot build an initrd.
  networking.hostName = "";
  system.name = "nixarchy";
  networking.networkmanager.enable = true;
  time.timeZone = account.timezone or "UTC";
  i18n.defaultLocale = "en_US.UTF-8";
  console.keyMap = account.keymap or "us";
  # NixOS copies the keymap into the initrd, and the offline switch cannot build
  # an initrd. Nothing is typed there: the real system sets its own keymap.
  boot.initrd.systemd.contents."/etc/vconsole.conf".source =
    lib.mkForce (pkgs.writeText "vconsole.conf" "KEYMAP=us\n");
  services.xserver.xkb = {
    layout = account.xkblayout or "us";
    variant = account.xkbvariant or "";
  };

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

  # --- the account -----------------------------------------------------------
  # The image ships no account. On first boot Nixarchy's wizard takes tty1,
  # holds the display manager back and asks for a keyboard, a user name, a
  # password, a hostname and a time zone. It writes the password's hash to
  # /var/lib/nixarchy/password.hash, switches to this flake built for the
  # account, then writes /var/lib/nixarchy/provisioned so it never runs again.
  programs.nixarchy.firstboot.enable = true;
  systemd.services.nixarchy-firstboot = {
    path = [ pkgs.git ];
    preStart = ''
      if [ ! -e /etc/nixos/flake.nix ]; then
        cp -rT --no-preserve=mode ${machineFlake} /etc/nixos
        git -C /etc/nixos init -q
      fi
    '';
  };

  # A null user, in the image, declares nothing here.
  users.users.${user} = {
    isNormalUser = true;
    # QEMU maps the Mac's shared files to uid 1000.
    uid = 1000;
    extraGroups = [ "networkmanager" "wheel" ];
    hashedPasswordFile = "/var/lib/nixarchy/password.hash";
  };

  # The switch evaluates /etc/nixos with no network: every flake input is here.
  system.extraDependencies =
    inputs.nixarchy.lib.inputSources (builtins.removeAttrs inputs [ "self" ])
    ++ lib.optionals (user == null) perUserInputs;

  # The journal on the virtio console too, the Mac's console.log, so a failed
  # first boot can be read without logging in.
  services.journald.settings.Journal = {
    ForwardToConsole = true;
    TTYPath = "/dev/hvc0";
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
