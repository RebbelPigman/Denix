{ self, inputs, ... }:
{
  flake.nixosModules.defaultHardware =
    {
      config,
      lib,
      pkgs,
      modulesPath,
      ...
    }:
    {
      # Placeholder root filesystem so `nix flake check` evaluates this template.
      # Replace with real `nixos-generate-config` output before installing.
      fileSystems."/" = {
        device = "/dev/disk/by-label/nixos";
        fsType = "ext4";
      };

      nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
    };
}
