{ self, inputs, ... }: {
  flake.nixosModules.yazi =
    { pkgs, lib, ... }:
    let
      c = self.lib.theme.colors;
      raw = self.lib.theme.raw;
      system = pkgs.stdenv.hostPlatform.system;
      myQutebrowser = self.packages.${system}.myQutebrowser;
      yaziFlavors = pkgs.fetchFromGitHub {
        owner = "yazi-rs";
        repo = "flavors";
        rev = "38c08d8eb9ea0d28c8c911a249a08f27ba2151ac";
        hash = "sha256-lITDt1QvL54u6gbJiGixPyP6lk72f3rkiNPDrUg6G8I=";
      };
      myVim = pkgs.vim-full.customize {
        name = "vim";
        vimrcConfig.customRC = ''
          set termguicolors
          set background=dark
          colorscheme catppuccin_mocha
        '';
        vimrcConfig.packages.catp = {
          start = [ pkgs.vimPlugins.catppuccin-vim ];
        };
      };
    in
    {
      environment.systemPackages = with pkgs; [
        yazi
        imv
        mpv
        myVim
      ];

      environment.etc.imv_config.text = ''
        [options]
        background = ${raw.base}
      '';

      environment.etc."mpv/mpv.conf".text = ''
        background-color='${c.base}'
        osd-color='${c.text}'
        osd-border-color='${c.base}'
        osd-shadow-color='${c.mantle}'
      '';

      environment.sessionVariables = {
        EDITOR = "vim";
        VISUAL = "vim";
      };

      xdg.mime.defaultApplications = {
        "image/jpeg" = "imv.desktop";
        "image/png" = "imv.desktop";
        "image/gif" = "imv.desktop";
        "image/webp" = "imv.desktop";
        "image/svg+xml" = "imv.desktop";
        "image/bmp" = "imv.desktop";
        "image/tiff" = "imv.desktop";
        "image/avif" = "imv.desktop";
        "image/heic" = "imv.desktop";
        "image/*" = "imv.desktop";

        "audio/mpeg" = "mpv.desktop";
        "audio/ogg" = "mpv.desktop";
        "audio/wav" = "mpv.desktop";
        "audio/aac" = "mpv.desktop";
        "audio/flac" = "mpv.desktop";
        "audio/mp4" = "mpv.desktop";
        "audio/webm" = "mpv.desktop";
        "audio/*" = "mpv.desktop";

        "video/mp4" = "mpv.desktop";
        "video/webm" = "mpv.desktop";
        "video/ogg" = "mpv.desktop";
        "video/x-matroska" = "mpv.desktop"; # .mkv
        "video/quicktime" = "mpv.desktop"; # .mov
        "video/x-msvideo" = "mpv.desktop"; # .avi
        "video/mp2t" = "mpv.desktop"; # .ts
        "video/*" = "mpv.desktop";

        "text/plain" = "vim.desktop";
        "text/*" = "vim.desktop";
        "application/json" = "vim.desktop";
        "application/x-shellscript" = "vim.desktop";
        "application/xml" = "vim.desktop";
        "application/yaml" = "vim.desktop";
        "application/toml" = "vim.desktop";
      };

      # Setting up yazi to open things propperly

      programs.yazi = {
        enable = true;
        flavors.catppuccin-mocha = "${yaziFlavors}/catppuccin-mocha.yazi";
        settings = {
          theme.flavor.dark = "catppuccin-mocha";
          yazi = {
            # === Text ===
            opener = {
              edit = [
                {
                  run = ''${myVim}/bin/vim "$@"'';
                  desc = "Edit with Vim";
                  block = true;
                }
              ];

              # === Media ===
              open = [
                {
                  run = ''${myQutebrowser}/bin/qutebrowser --target window "$@"'';
                  desc = "Open in qutebrowser";
                  orphan = true;
                }
              ];
              play = [
                {
                  run = ''${pkgs.mpv}/bin/mpv "$@"'';
                  desc = "Play in mpv";
                  orphan = true;
                }
              ];
            };
          };
        };
      };
    };
}
