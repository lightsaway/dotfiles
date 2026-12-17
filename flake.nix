{
  description = "atoshi's dotfiles - cross-platform Nix configuration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-darwin = {
      url = "github:LnL7/nix-darwin";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, home-manager, nix-darwin, ... }:
    let
      # Pure evaluations use the original profiles. Bootstrap passes the
      # invoking account explicitly, including across sudo on macOS.
      envOr = key: fallback:
        let value = builtins.getEnv key;
        in if value == "" then fallback else value;
      user = envOr "DOTFILES_USER" "atoshi";
      linux = system: home-manager.lib.homeManagerConfiguration {
        pkgs = nixpkgs.legacyPackages.${system};
        modules = [
          ./nix/home/common.nix
          ./nix/home/linux.nix
          {
            home.username = user;
            home.homeDirectory = envOr "DOTFILES_HOME" "/home/${user}";
          }
        ];
      };
    in {
      darwinConfigurations.atoshi-mac = nix-darwin.lib.darwinSystem {
        modules = [
          ./nix/hosts/darwin.nix
          home-manager.darwinModules.home-manager
          {
            nixpkgs.hostPlatform = "aarch64-darwin";
            system.primaryUser = user;
            users.users.${user}.home = envOr "DOTFILES_HOME" "/Users/${user}";
            home-manager.useGlobalPkgs = true;
            home-manager.useUserPackages = true;
            home-manager.users.${user}.imports = [
              ./nix/home/common.nix
              ./nix/home/darwin.nix
            ];
          }
        ];
      };
      homeConfigurations.atoshi-linux = linux "x86_64-linux";
      homeConfigurations.atoshi-linux-arm = linux "aarch64-linux";

      packages.aarch64-darwin.darwin-rebuild = nix-darwin.packages.aarch64-darwin.darwin-rebuild;
      packages.x86_64-linux.home-manager = home-manager.packages.x86_64-linux.home-manager;
      packages.aarch64-linux.home-manager = home-manager.packages.aarch64-linux.home-manager;

      checks.aarch64-darwin.default = self.darwinConfigurations.atoshi-mac.system;
      checks.x86_64-linux.default = self.homeConfigurations.atoshi-linux.activationPackage;
      checks.aarch64-linux.default = self.homeConfigurations.atoshi-linux-arm.activationPackage;
    };
}
