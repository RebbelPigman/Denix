{ ... }: {
  # Cursor IDE. pkgs.code-cursor wrapped via vscode-with-extensions:
  # Catppuccin Mocha theme, Google's Antigravity companion, and VSCodeVim
  # for vi motions in the editor (all three marketplace VSIX, not in the
  # nixpkgs set). commandLineArgs = "--classic" skips Cursor's Agents
  # Window on launch and opens straight into the IDE. Main program is
  # cursor. Remote-SSH is Cursor's own built-in feature (~/.cursor-server),
  # not a marketplace extension: Microsoft's ms-vscode-remote.remote-ssh
  # refuses to activate on non-Microsoft-branded builds, Cursor included.
  # homeModules.agents imports this. Do not also import it from a host
  # that already imports agents or hermes.
  flake.homeModules.cursor = { pkgs, config, ... }: {
    home.packages = [
      (pkgs.vscode-with-extensions.override {
        vscode = pkgs.code-cursor.override { commandLineArgs = "--classic"; };
        vscodeExtensions = pkgs.vscode-utils.extensionsFromVscodeMarketplace [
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
        ];
      })
    ];

    # Pin the active theme. Managed here; a GUI theme change gets reverted
    # by the next activation.
    home.file.".config/Cursor/User/settings.json".text = builtins.toJSON {
      "workbench.colorTheme" = "Catppuccin Mocha";
    };

    # alt+l focuses the Antigravity side panel (webview view
    # antigravity.panel, extension's own default binds are ctrl+l/cmd+l).
    home.file.".config/Cursor/User/keybindings.json".text = builtins.toJSON [
      {
        key = "alt+l";
        command = "antigravity.panel.focus";
      }
    ];

    # The Google.google-antigravity extension's own backend download is a
    # generic-Linux prebuilt agy binary that expects FHS glibc paths and
    # fails to exec on NixOS. It checks ~/.gemini/bin/agy for a working
    # binary before downloading one; point it at the already-patched
    # pkgs.antigravity-cli build instead.
    home.activation.linkAntigravityAgy = config.lib.dag.entryAfter [ "writeBoundary" ] ''
      mkdir -p "$HOME/.gemini/bin"
      ln -sf "${pkgs.antigravity-cli}/bin/agy" "$HOME/.gemini/bin/agy"
    '';
  };
}
