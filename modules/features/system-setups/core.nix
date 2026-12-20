{ self, inputs, ... }:
{
  flake.nixosModules.core =
    {
      config,
      pkgs,
      lib,
      ...
    }:
    let
      f = self.lib.theme.fonts;
    in
    {
      imports = [
        self.nixosModules.sway
        self.nixosModules.qutebrowser
        self.nixosModules.kitty
        self.nixosModules.kittyCursor
        self.nixosModules.bat
        self.nixosModules.atuin
        self.nixosModules.btop
        self.nixosModules.zellij
        self.nixosModules.fastfetch
        self.nixosModules.fzf
        self.nixosModules.yazi
        self.nixosModules.denixWeeklySwitch
      ];

      options.denix = {
        user = lib.mkOption {
          type = lib.types.str;
          default = "rebb";
          description = "Primary host user for Denix services, SSH, and rebuild tooling.";
        };
        flakePath = lib.mkOption {
          type = lib.types.str;
          default = "/home/${config.denix.user}/Dropbox/Projects/Denix";
          defaultText = lib.literalExpression ''"/home/''${config.denix.user}/Dropbox/Projects/Denix"'';
          description = "Absolute path to the local Denix flake checkout.";
        };
      };

      config = {
        time.timeZone = lib.mkDefault "Africa/Johannesburg";
        i18n.defaultLocale = lib.mkDefault "en_ZA.UTF-8";

        users.users.${config.denix.user} = {
          isNormalUser = lib.mkDefault true;
          description = lib.mkDefault config.denix.user;
          extraGroups = [
            "wheel"
            "networkmanager"
          ];
        };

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
          experimental-features = [
            "nix-command"
            "flakes"
          ];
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
            nerd-fonts.blex-mono # Latin + Nerd icons
            sarasa-gothic # CJK
          ];
          fontconfig = {
            enable = true;
            defaultFonts = {
              monospace = [
                f.family # Primary: Latin + all Nerd Font symbols
                f.cjkMono # Fallback: Japanese characters (double-width)
              ];
              sansSerif = [
                f.family
                f.cjkSans
              ];
              serif = [
                f.family
                f.cjkSans
              ];
              emoji = [ f.emoji ];
            };
          };
        };

        environment.systemPackages = with pkgs; [
          git
          gh
          wget
          lynx
          eza
          dust
          tldr
          atop
          htop
          powertop
          brightnessctl
          tela-circle-icon-theme
        ];

        xdg.mime.enable = true;

        # Link tracked avatar (~/.face for Noctalia/AccountsService, ~/.face.icon
        # for Plasma) and fallback wallpaper (~/.wallpaper) into every user home.
        systemd.user.tmpfiles.rules = [
          "L+ %h/.face - - - - ${self.lib.theme.assets.face}"
          "L+ %h/.face.icon - - - - ${self.lib.theme.assets.face}"
          "L+ %h/.wallpaper - - - - ${self.lib.theme.assets.wallpaper}"
        ];
      };
    };
}
