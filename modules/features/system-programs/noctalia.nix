{ self, ... }:
{
  # Wrapped Noctalia v5 desktop shell (native C++ / TOML).
  # Not a nixosModule. Callers use lib.getExe on packages.myNoctalia.
  # Reads base config from noctalia.toml, injects shared Catppuccin Mocha /
  # BlexMono theme values and the NixOS logo, validates the resulting TOML
  # against `noctalia config validate` at build time, and exposes it via
  # NOCTALIA_CONFIG_HOME (leaving ~/.local/state/noctalia/settings.toml
  # writable for runtime GUI overrides).
  perSystem =
    { pkgs, lib, ... }:
    let
      c = self.lib.theme.colors;
      f = self.lib.theme.fonts;
      nixLogo = "${pkgs.nixos-icons}/share/icons/hicolor/scalable/apps/nix-snowflake.svg";
      tomlFormat = pkgs.formats.toml { };
      settings = lib.recursiveUpdate (builtins.fromTOML (builtins.readFile ./noctalia.toml)) {
        shell.font_family = f.sans;
        wallpaper.fill_color = c.base;
        dock.launcher_custom_image = nixLogo;
        widget.control-center.custom_image = nixLogo;
      };
      configFile = tomlFormat.generate "config.toml" settings;
      configHome = pkgs.runCommand "noctalia-config-home" { } ''
        ${lib.getExe pkgs.noctalia} config validate ${configFile}
        mkdir -p "$out/noctalia"
        cp ${configFile} "$out/noctalia/config.toml"
      '';
    in
    {
      packages.myNoctalia = pkgs.symlinkJoin {
        name = "noctalia-wrapped-${pkgs.noctalia.version}";
        paths = [ pkgs.noctalia ];
        nativeBuildInputs = [ pkgs.makeBinaryWrapper ];
        postBuild = ''
          wrapProgram "$out/bin/noctalia" \
            --set-default NOCTALIA_CONFIG_HOME "${configHome}"
        '';
        passthru = {
          inherit configFile configHome;
        };
        meta = pkgs.noctalia.meta // {
          mainProgram = "noctalia";
        };
      };
    };
}
