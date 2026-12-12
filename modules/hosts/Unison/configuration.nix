{ self, ... }:
{
  flake.nixosModules.unisonConfiguration =
    { ... }:
    {
      imports = [
        self.nixosModules.unisonHardware
        self.nixosModules.myHomeManager
        self.nixosModules.workstation
        self.nixosModules.office
        self.nixosModules.game
        self.nixosModules.hermesRebuild
        self.nixosModules.lanSsh
      ];

      networking.hostName = "Unison";
      home-manager.users.rebb = self.homeModules.unisonHome;
      system.stateVersion = "26.05";
    };
}
