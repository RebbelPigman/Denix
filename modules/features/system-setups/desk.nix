{ self, inputs, ... }:
{
  flake.nixosModules.desk =
    { pkgs, lib, ... }:
    let
      # Sync ~/Wallpapers from RebbelPigman/catppuccin-mocha-wallpapers.
      # Works both when ~/Wallpapers is a standalone checkout (Aurelius) and
      # when lanShare symlinks ~/Wallpapers -> /mnt/hdd/Share/Wallpapers (Unison).
      wallpapersSync = pkgs.writeShellApplication {
        name = "denix-wallpapers-sync";
        runtimeInputs = [
          pkgs.git
          pkgs.openssh
        ];
        text = ''
          url="https://github.com/RebbelPigman/catppuccin-mocha-wallpapers.git"
          dest="$HOME/Wallpapers"
          export GIT_TERMINAL_PROMPT=0
          export GIT_SSH_COMMAND="ssh -F $HOME/.ssh/config -o BatchMode=yes -o IdentitiesOnly=yes"

          if [ ! -e "$dest" ] && [ ! -L "$dest" ]; then
            if ! git clone "$url" "$dest"; then
              echo "denix-wallpapers-sync: clone failed, left $dest absent" >&2
            fi
          elif [ -d "$dest/.git" ]; then
            origin="$(git -C "$dest" remote get-url origin 2>/dev/null || true)"
            case "$origin" in
              *RebbelPigman/catppuccin-mocha-wallpapers*)
                if ! git -C "$dest" pull --ff-only origin main; then
                  echo "denix-wallpapers-sync: pull failed, left $dest as-is" >&2
                fi
                ;;
              *)
                echo "denix-wallpapers-sync: left $dest (origin is not RebbelPigman/catppuccin-mocha-wallpapers)" >&2
                ;;
            esac
          else
            echo "denix-wallpapers-sync: left $dest (not a git checkout)" >&2
          fi
        '';
      };
    in
    {
      imports = [
        self.nixosModules.core
      ];

      services.gvfs.enable = true;

      systemd.user.services.denix-wallpapers-sync = {
        description = "Clone or fast-forward ~/Wallpapers from RebbelPigman/catppuccin-mocha-wallpapers";
        after = [ "network-online.target" ];
        wantedBy = [ "default.target" ];
        serviceConfig = {
          Type = "oneshot";
          ExecStart = lib.getExe wallpapersSync;
        };
      };

      # Nautilus / xdg-open handlers. mkForce wins over core's vim maps.
      xdg.mime.defaultApplications = {
        "inode/directory" = "org.gnome.Nautilus.desktop";

        # Text → Kate
        "text/plain" = lib.mkForce "org.kde.kate.desktop";
        "text/*" = lib.mkForce "org.kde.kate.desktop";
        "application/json" = lib.mkForce "org.kde.kate.desktop";
        "application/x-shellscript" = lib.mkForce "org.kde.kate.desktop";
        "application/xml" = lib.mkForce "org.kde.kate.desktop";
        "application/yaml" = lib.mkForce "org.kde.kate.desktop";
        "application/toml" = lib.mkForce "org.kde.kate.desktop";

        # Documents → Zathura
        "application/pdf" = "org.pwmt.zathura.desktop";
        "application/postscript" = "org.pwmt.zathura.desktop";
        "application/epub+zip" = "org.pwmt.zathura.desktop";
        "image/vnd.djvu" = "org.pwmt.zathura.desktop";

        # Torrents → qBittorrent
        "application/x-bittorrent" = "org.qbittorrent.qBittorrent.desktop";
        "x-scheme-handler/magnet" = "org.qbittorrent.qBittorrent.desktop";
      };

      environment.systemPackages = with pkgs; [
        nautilus
        kdePackages.kalk
        kdePackages.kate
        kdePackages.kolourpaint
        kdePackages.qt6ct
        qalculate-gtk
        adw-gtk3
        nwg-look
        zathura
        rmpc
        vlc
        qbittorrent
        pavucontrol
        wl-clipboard
        wayland-utils
        xdg-utils
        ffmpeg
        unzip
        zip
        p7zip
        unrar
        anki
        google-chrome
        obsidian
        dropbox
        brave
      ];
    };
}
