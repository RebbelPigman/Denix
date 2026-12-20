{ self, ... }: {
  # Cursor IDE. pkgs.code-cursor wrapped via vscode-with-extensions:
  # Catppuccin Mocha theme, Google's Antigravity companion, and VSCodeVim
  # for vi motions in the editor (all three marketplace VSIX, not in the
  # nixpkgs set). Claude Code comes from pkgs.vscode-extensions. commandLineArgs = "--classic" skips Cursor's Agents
  # Window on launch and opens straight into the IDE. Main program is
  # cursor. Remote-SSH is anysphere.remote-ssh: not bundled, Cursor installs
  # it on demand from its own gallery (marketplace.cursorapi.com, not Open
  # VSX or Microsoft's). The wrapper's --extensions-dir is read-only, so it
  # is pinned here. Microsoft's ms-vscode-remote.remote-ssh refuses to
  # activate on non-Microsoft-branded builds, Cursor included.
  # Imports homeModules.agents (CLIs + per-girl launchers). Import cursor on a
  # host that wants the IDE; it may sit beside agentgarden (agents dedups by key).
  flake.homeModules.cursor = { pkgs, config, ... }: {
    imports = [ self.homeModules.agents ];
    home.packages = [
      (pkgs.vscode-with-extensions.override {
        vscode = pkgs.code-cursor.override { commandLineArgs = "--classic"; };
        vscodeExtensions =
          pkgs.vscode-utils.extensionsFromVscodeMarketplace [
            {
              name = "catppuccin-vsc";
              publisher = "Catppuccin";
              version = "3.19.0";
              sha256 = "sha256-6/NHZkg37b6RyZIP89FMltSii+7sC5UTfHYFgyYyl4A=";
            }
            {
              name = "google-antigravity";
              publisher = "Google";
              version = "1.14.0";
              sha256 = "sha256-8B2vzI1/zx6PIxeN0N5/F4xbFIXDMczYfgP+ubfqDaE=";
            }
            {
              name = "vim";
              publisher = "vscodevim";
              version = "1.33.1";
              sha256 = "sha256-P8uhtQ5+mMsBlpqIVCw3ewj+ky0IFK4b62SbVnFM1I8=";
            }
          ]
          ++ [
            (pkgs.vscode-utils.buildVscodeMarketplaceExtension {
              mktplcRef = {
                name = "remote-ssh";
                publisher = "anysphere";
                version = "1.1.19";
              };
              vsix = pkgs.fetchurl {
                name = "anysphere-remote-ssh-1.1.19.vsix";
                url = "https://marketplace.cursorapi.com/downloads/production/extensions/73a45d83-83c7-4b22-bebf-c9130b0ab3f3/1.1.19/Microsoft.VisualStudio.Services.VSIXPackage";
                hash = "sha256-Xle5lqwoB6gXfKxYf6fprNwEJmL2sSwEvB2Dheok3L4=";
              };
            })
          ]
          ++ [
            # Claude Code (anthropic.claude-code) from the nixpkgs set.
            pkgs.vscode-extensions.anthropic.claude-code
          ];
      })
    ];

    # Pin the active theme and default integrated-terminal shell. Managed
    # here; a GUI change gets reverted by the next activation. Same shell
    # pin as kitty's `shell = "fish"` in catfish.nix, via VS Code's terminal
    # profile settings instead of a program option.
    home.file.".config/Cursor/User/settings.json".text = builtins.toJSON {
      "workbench.colorTheme" = "Catppuccin Mocha";
      "terminal.integrated.defaultProfile.linux" = "fish";
      "terminal.integrated.profiles.linux" = {
        "fish" = {
          path = "${pkgs.fish}/bin/fish";
        };
      };
    };

    # alt+l focuses the Antigravity side panel (webview view
    # antigravity.panel, extension's own default binds are ctrl+l/cmd+l).
    home.file.".config/Cursor/User/keybindings.json".text = builtins.toJSON [
      {
        key = "alt+l";
        command = "antigravity.panel.focus";
      }
    ];

    # A prior attempt symlinked the extension's install target at
    # ~/.gemini/bin/agy to pkgs.antigravity-cli. That package fetches the
    # same cli_linux_x64.tar.gz artifact the extension downloads, but an
    # old pinned version (1.2.3; the live auto-updater serves 1.5.25+) of
    # what nixpkgs itself describes as "a Go-based terminal user interface
    # (TUI) agent client" -- --hub mode on that build tries to init a TUI
    # and dies with no TTY (bubbletea: could not open TTY), which looks
    # like a login/connection failure on whatever port Cursor opens. Clean
    # up that symlink if still present so the extension downloads its own
    # (current, protocol-matching) backend; nixLd on the host makes that
    # download actually executable on NixOS (see nix-ld.nix).
    home.activation.removeAntigravityAgyOverride = config.lib.dag.entryAfter [ "writeBoundary" ] ''
      if [ -L "$HOME/.gemini/bin/agy" ]; then
        case "$(readlink "$HOME/.gemini/bin/agy")" in
          */antigravity-cli-*) rm -f "$HOME/.gemini/bin/agy" ;;
        esac
      fi
    '';
  };
}
