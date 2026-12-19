{ lib, ... }:
let
  # Catppuccin Mocha palette (bare 6-digit hex, without leading '#').
  raw = {
    rosewater = "f5e0dc";
    flamingo = "f2cdcd";
    pink = "f5c2e7";
    mauve = "cba6f7";
    red = "f38ba8";
    maroon = "eba0ac";
    peach = "fab387";
    yellow = "f9e2af";
    green = "a6e3a1";
    teal = "94e2d5";
    sky = "89dceb";
    sapphire = "74c7ec";
    blue = "89b4fa";
    lavender = "b4befe";
    text = "cdd6f4";
    subtext1 = "bac2de";
    subtext0 = "a6adc8";
    overlay2 = "9399b2";
    overlay1 = "7f849c";
    overlay0 = "6c7086";
    surface2 = "585b70";
    surface1 = "45475a";
    surface0 = "313244";
    base = "1e1e2e";
    mantle = "181825";
    crust = "11111b";
  };

  colors = lib.mapAttrs (_: v: "#${v}") raw;

  fonts = {
    family = "BlexMono";
    sans = "BlexMono Nerd Font";
    mono = "BlexMono Nerd Font Mono";
    cjkMono = "Sarasa Mono J";
    cjkSans = "Sarasa Gothic J";
    emoji = "Symbols Nerd Font";
  };

  assets = {
    face = ./assets/face.png;
    wallpaper = ./assets/wallpaper.png;
  };
in
{
  # Shared Catppuccin Mocha palette, font definitions, and user assets.
  # Exposed on flake.lib.theme so perSystem wrappers, NixOS modules, and
  # Home Manager modules read from one source of truth.
  flake.lib.theme = {
    inherit
      raw
      colors
      fonts
      assets
      ;
  };
}
