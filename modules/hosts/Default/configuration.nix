{ self, ... }:
{
  flake.nixosModules.defaultConfiguration =
    { ... }:
    {
      imports = [
        self.nixosModules.core
        self.nixosModules.defaultHardware
        self.nixosModules.myHomeManager
        self.nixosModules.workstation
      ];

      denix.user = "john";

      networking.hostName = "default";
      home-manager.users.john = self.homeModules.johnModule;
      system.stateVersion = "26.05";
    };
}
