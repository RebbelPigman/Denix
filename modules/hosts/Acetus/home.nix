{
  self,
  inputs,
  lib,
  ...
}:
{

  flake.homeConfigurations.rebbAcetus = inputs.home-manager.lib.homeManagerConfiguration {
    pkgs = import inputs.nixpkgs {
      # legacy `system` is rewritten to localSystem. Do not pass `system`.
      localSystem = "x86_64-linux";
      config.allowUnfree = true;
    };
    extraSpecialArgs = {
      inherit inputs;
    };
    modules = [
      self.homeModules.acetusHome
      {
        home = {
          username = "rebb";
          homeDirectory = "/home/rebb";
        };
      }
    ];
  };

  flake.homeModules.acetusHome =
    {
      pkgs,
      inputs,
      lib,
      ...
    }:
    {
      imports = [
        self.homeModules.lanSshClient
      ];

      # Open item: no github.com IdentityFile set here. Once HM owns
      # ~/.ssh/config on this host, a non-default github key path must be
      # added or git SSH over that remote loses its key.

      home = {
        stateVersion = "25.11";
      };
    };
}
