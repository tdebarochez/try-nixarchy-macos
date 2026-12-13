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

  outputs = { nixpkgs, nixarchy, ... }@inputs: {
    nixosConfigurations.factory = nixpkgs.lib.nixosSystem {
      specialArgs = { inherit inputs; };
      modules = [
        nixarchy.nixosModules.nixarchy
        ./factory.nix
      ];
    };

    # nix build .#image  ->  result/nixos.img
    packages.aarch64-linux.image =
      inputs.self.nixosConfigurations.factory.config.system.build.factoryImage;
  };
}
