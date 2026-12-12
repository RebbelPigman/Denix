{
  self,
  inputs,
  lib,
  ...
}:
{

  flake.homeConfigurations.john = inputs.home-manager.lib.homeManagerConfiguration {
    pkgs = import inputs.nixpkgs {
      # legacy `system` is rewritten to localSystem. Do not pass `system`.
      localSystem = "x86_64-linux";
    };
    extraSpecialArgs = {
      inherit inputs;
    };
    modules = [
      self.homeModules.johnModule # required
      {
        home = {
          username = "john";
          homeDirectory = "/home/john";
        };
      }
    ];
  };

  flake.homeModules.johnModule = { pkgs, lib, ... }: {
    # Enter main home manager settings here
    programs.bash.enable = true;
    home.stateVersion = "26.05";
  };
}
