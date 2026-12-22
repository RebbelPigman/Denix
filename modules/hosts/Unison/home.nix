{
  self,
  inputs,
  lib,
  ...
}:
{

  flake.homeConfigurations.rebbUnison = inputs.home-manager.lib.homeManagerConfiguration {
    pkgs = import inputs.nixpkgs {
      # legacy `system` is rewritten to localSystem. Do not pass `system`.
      localSystem = "x86_64-linux";
      config.allowUnfree = true;
    };
    extraSpecialArgs = {
      inherit inputs;
    };
    modules = [
      self.homeModules.unisonHome
      {
        home = {
          username = "rebb";
          homeDirectory = "/home/rebb";
        };
      }
    ];
  };

  flake.homeModules.unisonHome =
    {
      pkgs,
      inputs,
      lib,
      ...
    }:
    {
      imports = [
        self.homeModules.catfish
        self.homeModules.agentgarden
        self.homeModules.cursor
        self.homeModules.jupyter
        self.homeModules.lanSshClient
        self.homeModules.gardenWatch
      ];

      # Preserve Unison's github identity path when HM owns ~/.ssh/config.
      programs.ssh.settings."github.com" = {
        HostName = "github.com";
        User = "git";
        IdentityFile = "~/.ssh/id_ed25519_github";
        IdentitiesOnly = true;
      };

      programs.bash.enable = true;
      home = {
        stateVersion = "26.05";
      };
    };
}
