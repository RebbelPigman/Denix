{ self, ... }:
{
  flake.nixosModules.defaultConfiguration =
    { pkgs, ... }:
    {
      imports = [
        self.nixosModules.core
        self.nixosModules.defaultHardware
        self.nixosModules.myHomeManager
      ];

      denix.user = "john";

      boot = {
        loader = {
          systemd-boot.enable = true;
          efi.canTouchEfiVariables = true;
        };
        kernelPackages = pkgs.linuxPackages_latest;
      };

      networking.hostName = "default";
      home-manager.users.john = self.homeModules.johnModule;
      system.stateVersion = "26.05";

      # Bluetooth (noctalia)
      hardware.bluetooth = {
        enable = true;
        powerOnBoot = true;
      };

      # Power management (noctalia)
      services = {
        power-profiles-daemon.enable = true;
        upower.enable = true;
      };
    };
}
