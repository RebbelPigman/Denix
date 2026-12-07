{ self, inputs, ... }: {
  flake.nixosModules.bat = { pkgs, lib, ... }:
  let
    batTheme = pkgs.fetchurl {
      name = "catppuccin-mocha.tmTheme";
      url = "https://raw.githubusercontent.com/catppuccin/bat/main/themes/Catppuccin%20Mocha.tmTheme";
      hash = "sha256-OVVm8IzrMBuTa5HAd2kO+U9662UbEhVT8gHJnCvUqnc=";
    };
  in {
    programs.bat = {
      enable = true;
      settings.theme = "Catppuccin Mocha";
    };

    environment.etc."bat/themes/Catppuccin Mocha.tmTheme".source = batTheme;
  };
}
