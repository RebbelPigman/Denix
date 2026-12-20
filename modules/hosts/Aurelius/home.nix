{
  self,
  inputs,
  lib,
  ...
}:
{

  flake.homeConfigurations.rebbAurelius = inputs.home-manager.lib.homeManagerConfiguration {
    pkgs = import inputs.nixpkgs {
      # legacy `system` is rewritten to localSystem. Do not pass `system`.
      localSystem = "x86_64-linux";
      config.allowUnfree = true;
    };
    extraSpecialArgs = {
      inherit inputs;
    };
    modules = [
      self.homeModules.aureliusHome
      {
        home = {
          username = "rebb";
          homeDirectory = "/home/rebb";
        };
      }
    ];
  };

  flake.homeModules.aureliusHome =
    {
      pkgs,
      inputs,
      lib,
      ...
    }:
    {
      imports = [
        self.homeModules.catfish
        self.homeModules.tela
        self.homeModules.jupyter
        self.homeModules.cursor
        self.homeModules.quarto
        self.homeModules.lanSshClient
        self.homeModules.hermesRemoteWebui
      ];

      # Preserve Aurelius's github identity path when HM owns ~/.ssh/config.
      programs.ssh.settings."github.com" = {
        HostName = "github.com";
        User = "git";
        IdentityFile = "~/.ssh/GH";
        IdentitiesOnly = true;
      };

      programs.bash.enable = true;
      home = {
        stateVersion = "26.05";
      };
    };
}
