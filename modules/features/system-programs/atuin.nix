{ self, inputs, ... }: {
  flake.nixosModules.atuin =
    { pkgs, lib, ... }:
    let
      atuinTheme = pkgs.fetchurl {
        name = "catppuccin-mocha-mauve.toml";
        url = "https://raw.githubusercontent.com/catppuccin/atuin/68aa64b77573c235044b614e752a781701af4eec/themes/mocha/catppuccin-mocha-mauve.toml";
        hash = "sha256-X66L7YmWQ4ClPeQoFhXkkWXPrmpLwWfHcDNbvnc+K3g=";
      };
    in
    {
      programs.atuin = {
        enable = true;
        daemon.enable = false;
        enableFishIntegration = false;
        enableBashIntegration = false;
        enableZshIntegration = false;
        settings.theme.name = "catppuccin-mocha-mauve";
      };

      environment.etc."atuin/themes/catppuccin-mocha-mauve.toml".source = atuinTheme;
    };
}
