{ self, inputs, ... }:
{
  # Wrapped fuzzel. One config for niri (Mod+D) and sway ($menu).
  # Not a nixosModule. Callers use lib.getExe on packages.myFuzzel.
  # Catppuccin Mocha. Accents: mauve (prompt, border), peach (matches),
  # green (matches in the selected row). Radius follows niri's 12 px windows.
  perSystem =
    { pkgs, ... }:
    let
      c = self.lib.theme.raw;
      f = self.lib.theme.fonts;
    in
    {
      packages.myFuzzel = inputs.wrapper-modules.wrappers.fuzzel.wrap {
        inherit pkgs;
        settings = {
          main = {
            font = "${f.mono}:size=12";
            terminal = "kitty";
            icon-theme = "Tela-circle-dark";
            prompt = ''"❯ "'';
            width = 45;
            lines = 10;
            horizontal-pad = 24;
            vertical-pad = 16;
            inner-pad = 8;
          };
          colors = {
            background = "${c.base}e6"; # base, slight transparency
            text = "${c.text}ff";
            message = "${c.subtext0}ff";
            prompt = "${c.mauve}ff";
            placeholder = "${c.overlay0}ff";
            input = "${c.text}ff";
            match = "${c.peach}ff";
            selection = "${c.surface0}ff";
            selection-text = "${c.text}ff";
            selection-match = "${c.green}ff";
            counter = "${c.overlay0}ff";
            border = "${c.mauve}ff";
          };
          border = {
            width = 2;
            radius = 12;
            selection-radius = 8;
          };
        };
      };
    };
}
