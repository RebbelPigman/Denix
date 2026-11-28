{ self, inputs, ... }: {
  # Wrapped fuzzel. One config for niri (Mod+D) and sway ($menu).
  # Not a nixosModule. Callers use lib.getExe on packages.myFuzzel.
  # Catppuccin Mocha. Accents: mauve (prompt, border), peach (matches),
  # green (matches in the selected row). Radius follows niri's 12 px windows.
  perSystem = { pkgs, ... }: {
    packages.myFuzzel = inputs.wrapper-modules.wrappers.fuzzel.wrap {
      inherit pkgs;
      settings = {
        main = {
          font = "BlexMono Nerd Font Mono:size=12";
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
          background = "1e1e2ee6";      # base, slight transparency
          text = "cdd6f4ff";            # text
          message = "a6adc8ff";         # subtext0
          prompt = "cba6f7ff";          # mauve
          placeholder = "6c7086ff";     # overlay0
          input = "cdd6f4ff";           # text
          match = "fab387ff";           # peach
          selection = "313244ff";       # surface0
          selection-text = "cdd6f4ff";  # text
          selection-match = "a6e3a1ff"; # green
          counter = "6c7086ff";         # overlay0
          border = "cba6f7ff";          # mauve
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
