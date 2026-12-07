{ self, inputs, ... }: {
  flake.nixosModules.core = { pkgs, lib, ... }: {
    imports = [
      self.nixosModules.sway
      self.nixosModules.qutebrowser
      self.nixosModules.kitty
      self.nixosModules.bat
      self.nixosModules.atuin
      self.nixosModules.vim
      self.nixosModules.btop
      self.nixosModules.swaylock
      self.nixosModules.mpv
      self.nixosModules.imv
      self.nixosModules.zellij
      self.nixosModules.fastfetch
      self.nixosModules.fzf
      self.nixosModules.yazi
    ];

    # No Xorg. ly must not start or list an X session.
    # plasmax11.desktop still exists in the plasma session package;
    # an empty xsessions dir keeps it out of ly.
    services.displayManager.ly = {
      enable = true;
      x11Support = false;
      settings = {
        x_cmd = "";
        xauth_cmd = "";
        xsessions = "${pkgs.runCommand "no-xsessions" { } ''
          mkdir -p $out
        ''}";
      };
    };
    services.gnome.gnome-keyring.enable = true;
    services.xserver.enable = false;

    networking.networkmanager.enable = true;

    nixpkgs.config.allowUnfree = true;

    nix.settings = {
      experimental-features = [ "nix-command" "flakes" ];
      # Hermes Agent flake has no cache.nixos.org hits; CI pushes to this public cache.
      extra-substituters = [ "https://hermes-agent.cachix.org" ];
      extra-trusted-public-keys = [
        "hermes-agent.cachix.org-1:jN3pjR50Mxi4SESKC/FIMNM6/LCosvPk2VUwzVvebzU="
      ];
      connect-timeout = 30;
      stalled-download-timeout = 300;
    };

    security.polkit.enable = true;

	fonts = {
      enableDefaultPackages = true;
      fontDir.enable = true;
      packages = with pkgs; [
        nerd-fonts.blex-mono      # Latin + Nerd icons
        sarasa-gothic             # CJK
	  ];
      fontconfig = {
        enable = true;
        defaultFonts = {
          monospace = [
            "BlexMono"           # Primary: Latin + all Nerd Font symbols
            "Sarasa Mono J"      # Fallback: Japanese characters (double-width)
          ];
          sansSerif = [ "BlexMono" "Sarasa Gothic J" ];
          serif     = [ "BlexMono" "Sarasa Gothic J" ];
          emoji     = [ "Symbols Nerd Font" ];
        };
      };
    };

    environment.systemPackages = with pkgs; [
      git  wget  lynx
      eza  dust  tldr
      atop  htop  powertop
      brightnessctl
    ];

    xdg.mime.enable = true;
  };
}
