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
        self.nixosModules.coms
        self.nixosModules.hermesRebuild
        self.nixosModules.lanSsh
        self.nixosModules.gdrive
        self.nixosModules.lanShare
        self.nixosModules.raplReadable
      ];

      networking.hostName = "Unison";
      home-manager.users.rebb = self.homeModules.unisonHome;
      system.stateVersion = "26.05";
    };
}
