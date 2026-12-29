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
          default = "/home/${config.denix.user}/Dropbox/AgentGarden/Projects/Denix";
          defaultText = lib.literalExpression ''"/home/''${config.denix.user}/Dropbox/AgentGarden/Projects/Denix"'';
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
        # ly logs the user straight into the host's default session through the
        # ly-autologin PAM service. Each desktop then locks itself once its
        # login-time services are up (packages.lockAfterStart below).
        services.displayManager.autoLogin = {
          enable = lib.mkDefault true;
          user = lib.mkDefault config.denix.user;
        };
        # Weaker than mkDefault: plasma6 / niri set their own default session.
        # Sway-only hosts (Acetus) would otherwise have no autologin session.
        services.displayManager.defaultSession = lib.mkOverride 1001 "sway";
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
          smartmontools
          nvme-cli
          lm_sensors
          pciutils
          usbutils
          mtr
          duf
          nix-tree
          nvd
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

  # Session-start lock for the core autologin. Sway, niri and plasma call it
  # with their own locker: lock-after-start [-p PROC] LOCK_CMD...
  # Acts only on an ly-autologin session (a typed ly login is not locked twice).
  # Waits for PROC (if given), then for the user manager's start jobs
  # (services + xdg autostart units) to drain, then retries LOCK_CMD until it
  # succeeds. Locks anyway after the 90 s drain timeout.
  perSystem =
    { pkgs, ... }:
    {
      packages.lockAfterStart = pkgs.writeShellApplication {
        name = "lock-after-start";
        runtimeInputs = with pkgs; [
          systemd
          procps
          coreutils
        ];
        text = ''
          proc=""
          if [ "''${1:-}" = "-p" ]; then
            proc="$2"
            shift 2
          fi
          sid="''${XDG_SESSION_ID:-$(loginctl show-user "$(id -un)" -p Display --value 2>/dev/null || true)}"
          [ -n "$sid" ] || exit 0
          [ "$(loginctl show-session "$sid" -p Service --value 2>/dev/null || true)" = "ly-autologin" ] || exit 0

          deadline=$((SECONDS + 90))
          if [ -n "$proc" ]; then
            until pgrep -u "$(id -u)" -x "$proc" >/dev/null || [ "$SECONDS" -ge "$deadline" ]; do
              sleep 0.5
            done
          fi
          idle=0
          while [ "$idle" -lt 3 ] && [ "$SECONDS" -lt "$deadline" ]; do
            if [ -z "$(systemctl --user list-jobs --no-legend 2>/dev/null || true)" ]; then
              idle=$((idle + 1))
            else
              idle=0
            fi
            sleep 1
          done

          for _ in $(seq 1 30); do
            if "$@"; then
              exit 0
            fi
            sleep 1
          done
          echo "lock-after-start: lock command never succeeded: $*" >&2
          exit 1
        '';
      };
    };
}
