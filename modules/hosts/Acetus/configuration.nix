{ self, ... }:
{
  flake.nixosModules.acetusConfiguration =
    { ... }:
    {
      imports = [
        self.nixosModules.acetusHardware
        self.nixosModules.core
        self.nixosModules.myHomeManager
        self.nixosModules.lanSsh
        self.nixosModules.tailscale
      ];

      boot.loader.grub = {
        enable = true;
        device = "/dev/sda";
      };

      networking.hostName = "Acetus";
      home-manager.users.rebb = self.homeModules.acetusHome;
      system.stateVersion = "25.11";
    };
}
