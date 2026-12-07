{ ... }: {
  # Cursor IDE. pkgs.code-cursor wrapped via vscode-with-extensions:
  # remote-ssh (nixpkgs vscode-extensions set), Catppuccin Mocha theme and
  # Google's Antigravity companion extension (both marketplace VSIX, not in
  # the nixpkgs set). Main program is cursor.
  # homeModules.agents imports this. Do not also import it from a host
  # that already imports agents or hermes.
  flake.homeModules.cursor = { pkgs, ... }: {
    home.packages = [
      (pkgs.vscode-with-extensions.override {
        vscode = pkgs.code-cursor;
        vscodeExtensions = (with pkgs.vscode-extensions; [
          ms-vscode-remote.remote-ssh
        ]) ++ pkgs.vscode-utils.extensionsFromVscodeMarketplace [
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
        ];
      })
    ];

    # Pin the active theme. Managed here; a GUI theme change gets reverted
    # by the next activation.
    home.file.".config/Cursor/User/settings.json".text = builtins.toJSON {
      "workbench.colorTheme" = "Catppuccin Mocha";
    };
  };
}
