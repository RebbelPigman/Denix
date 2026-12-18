{
  inputs,
  lib,
  flake-parts-lib,
  ...
}:
{
  imports = [
    inputs.home-manager.flakeModules.home-manager
  ];

  # Allow multiple modules (e.g. agentgarden.nix, theme.nix) to contribute to flake.lib.
  options.flake = flake-parts-lib.mkSubmoduleOptions {
    lib = lib.mkOption {
      type = lib.types.lazyAttrsOf lib.types.raw;
      default = { };
      description = "Shared flake library values and helpers merged across modules.";
    };
  };

  config = {
    systems = [ "x86_64-linux" ];

    perSystem =
      { pkgs, ... }:
      {
        formatter = pkgs.nixfmt-tree;
      };
  };
}
