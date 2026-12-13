{
  description = "Try nixarchy on a Mac: an aarch64 nixarchy disk image for the Try Omarchy launcher";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixarchy = {
      url = "github:olafkfreund/nixarchy/release";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
      inputs.home-manager-stable.follows = "home-manager";
    };
  };

  # The image copies this flake to /etc/nixos. Nixarchy's first-boot wizard
  # renames the one directory under hosts/ to the chosen hostname, writes its
  # account.nix, then switches to nixosConfigurations.<hostname>.
  outputs = { nixpkgs, nixarchy, ... }@inputs:
    let
      inherit (nixpkgs) lib;
      machine = name: lib.nixosSystem {
        specialArgs = {
          inherit inputs;
          account = import (./hosts + "/${name}/account.nix");
        };
        modules = [
          nixarchy.nixosModules.nixarchy
          ./factory.nix
        ];
      };
      hosts = lib.attrNames (lib.filterAttrs (_: kind: kind == "directory") (builtins.readDir ./hosts));
    in
    {
      nixosConfigurations = lib.genAttrs hosts machine;

      # nix build .#image  ->  result/nixos.img
      packages.aarch64-linux.image = (machine "nixarchy").config.system.build.factoryImage;
    };
}
