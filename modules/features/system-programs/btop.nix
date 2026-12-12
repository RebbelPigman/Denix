{ self, inputs, ... }: {
  flake.nixosModules.btop =
    { pkgs, lib, ... }:
    let
      btopTheme = pkgs.fetchurl {
        name = "catppuccin_mocha.theme";
        url = "https://raw.githubusercontent.com/catppuccin/btop/f437574b600f1c6d932627050b15ff5153b58fa3/themes/catppuccin_mocha.theme";
        hash = "sha256-THRpq5vaKCwf9gaso3ycC4TNDLZtBB5Ofh/tOXkfRkQ=";
      };
      btopThemes = pkgs.runCommand "btop-themes" { } ''
        mkdir -p $out
        cp ${btopTheme} $out/catppuccin_mocha.theme
      '';
      btopConf = pkgs.writeText "btop.conf" ''
        color_theme = "catppuccin_mocha"
        theme_background = True
        truecolor = True
      '';
    in
    {
      environment.systemPackages = with pkgs; [
        (lib.hiPrio (
          writeShellScriptBin "btop" ''
            exec ${lib.getExe btop} --config ${btopConf} --themes-dir ${btopThemes} "$@"
          ''
        ))
      ];
    };
}
