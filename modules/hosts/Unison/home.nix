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
      config,
      ...
    }:
    {
      imports = [
        self.homeModules.catfish
        self.homeModules.agentgarden
        self.homeModules.localAi
        self.homeModules.cursor
        self.homeModules.jupyter
        self.homeModules.quarto
        self.homeModules.lanSshClient
        self.homeModules.gardenWatch
      ];

      # GTX 1650 Mobile (sm_75, 4 GB, PRIME offload) and Garden personas.
      denix.localai = {
        cudaArch = "7.5";
        usePrimeOffload = true;
        llama = {
          cudaSupport = true;
          personaDir = "${config.home.homeDirectory}/Dropbox/AgentGarden/Library/QAC/PersonaVault";
        };
        comfyui = {
          outputDir = "/mnt/hdd/AI/ComfyUI/output";
          # --fp32-vae: fp16 VAE decode gives black images on this card.
          extraArgs = [
            "--lowvram"
            "--disable-smart-memory"
            "--fp32-vae"
          ];
        };
        training = {
          dataDir = "/mnt/hdd/AI/train";
          hfCache = "/mnt/hdd/AI/hf";
        };
      };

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
