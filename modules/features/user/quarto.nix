{ ... }: {
  # Quarto publishing CLI (pkgs.quarto). niri Mod+F11 opens it in a held
  # kitty window. aureliusHome imports this.
  flake.homeModules.quarto = { pkgs, ... }: {
    home.packages = [ pkgs.quarto ];
  };
}
