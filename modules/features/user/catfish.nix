{ self, inputs, ... }: {
  # Shared Home Manager fish + kitty.
  # Import from a host home module:
  #   flake.homeModules.aureliusHome = { pkgs, lib, ... }: {
  #     imports = [ self.homeModules.catfish ];
  #     # host-only overlays below
  #   };
  flake.homeModules.catfish =
    {
      pkgs,
      lib,
      config,
      ...
    }:
    let
      flake = config.denix.flakePath;
    in
    {
      imports = [
        self.homeModules.denix
      ];

      programs.fish = {
        enable = true;
        shellAliases = {
          ff = "fastfetch";
          yz = "yazi";
          vi = "nvim";
          vim = "nvim";
          python = "python -q";
          python3 = "python3 -q";
          qedu = "quarto-open ~/Dropbox/AgentGarden/Projects/Eduvos";
        };
        shellAbbrs = {
          # hostName matches the flake attr on current hosts
          nixos-test = "/run/wrappers/bin/sudo -n /run/current-system/sw/bin/nixos-rebuild test --flake ${flake}";
          nixos-switch = "/run/wrappers/bin/sudo -n /run/current-system/sw/bin/nixos-rebuild switch --flake ${flake}";
          nixos = "cd ${flake} && hermes chat --toolsets terminal,file";
          program = "cd ~/Dropbox/AgentGarden/Projects && hermes -p programmer chat --toolsets terminal,file";
          obsidian-hermes = "cd ~/Dropbox/Obsidian && hermes -p obsidian chat --toolsets terminal,file";
          hermes = "hermes chat";
          git-acp = {
            expansion = "git add -A && git commit -m \"%\" && env GIT_SSH_COMMAND='ssh -F ~/.ssh/config -o BatchMode=yes -o IdentitiesOnly=yes' git push";
            setCursor = true;
          };
        };
        interactiveShellInit = ''
          set fish_greeting # Disable greeting
          zoxide init fish | source
          direnv hook fish | source
        '';
      };

      programs.bash.shellAliases = {
        python = "python -q";
        python3 = "python3 -q";
      };

      programs.kitty = {
        enable = true;
        extraConfig = ''
          include ${self.packages.${pkgs.stdenv.hostPlatform.system}.myKittyConfig}
          shell fish
        '';
      };

      home.packages = [
        pkgs.neovim
        pkgs.visidata
        pkgs.ripgrep
        pkgs.zoxide
        pkgs.yq
        pkgs.glow
        pkgs.delta
        pkgs.direnv
        pkgs.just
        pkgs.uv
        pkgs.shellcheck
        pkgs.shfmt
        pkgs.iamb
      ];

      # Mocha accents on the terminal background. visidata 3.4 has no hex;
      # a 256-color bg (235) reads grey next to kitty Mocha (#1e1e2e). Empty
      # color_default keeps kitty's bg.
      home.file.".visidatarc".text = ''
        from visidata import vd, options
        vd.themes["catppuccin-mocha"] = dict(
            color_default="",
            color_default_hdr="bold 183",
            color_bottom_hdr="underline 189",
            color_current_row="reverse",
            color_current_col="183",
            color_current_hdr="bold reverse",
            color_column_sep="243",
            color_key_col="183",
            color_edit_cell="111 blue",
            color_selected_row="on 183",
            color_note_row="223 yellow",
            color_note_type="111 blue",
            color_warning="216 yellow",
            color_error="211 red",
            color_status="bold 189",
            color_menu="189",
            color_menu_active="reverse 183",
            color_menu_help="243",
            color_active_status="reverse 183",
            color_inactive_status="243",
            color_working="bold 151 green",
            color_add_pending="151 green",
            color_change_pending="reverse 223 yellow",
            color_delete_pending="211 red",
            plot_colors="111 151 223 211 183 216",
        )
        options.theme = "catppuccin-mocha"
      '';

      # Mutable checkout so a later push to that repo lands on the next activation.
      # Do not clobber a checkout whose origin is not this repo.
      home.activation.pullNvim = config.lib.dag.entryAfter [ "writeBoundary" ] ''
        url=https://github.com/RebbelPigman/nvim
        dest="$HOME/.config/nvim"
        git=${pkgs.git}/bin/git
        export GIT_TERMINAL_PROMPT=0
        run mkdir -p "$HOME/.config"
        if [ ! -e "$dest" ]; then
          if ! $git clone "$url" "$dest"; then
            echo "pullNvim: clone failed, left $dest absent" >&2
          fi
        elif [ -d "$dest/.git" ]; then
          origin=$($git -C "$dest" remote get-url origin 2>/dev/null || true)
          case "$origin" in
            *RebbelPigman/nvim*)
              if ! $git -C "$dest" pull --ff-only; then
                echo "pullNvim: pull failed, left $dest as-is" >&2
              fi
              ;;
            *)
              echo "pullNvim: left $dest (origin is not RebbelPigman/nvim)" >&2
              ;;
          esac
        else
          echo "pullNvim: left $dest (not a git checkout)" >&2
        fi
      '';
    };
}
