{ self, ... }:
{
  flake.nixosModules.aureliusConfiguration =
    { ... }:
    {
      imports = [
        self.nixosModules.aureliusHardware
        self.nixosModules.myHomeManager
        self.nixosModules.workstation
        self.nixosModules.desk
        self.nixosModules.niri
        self.nixosModules.coms
        self.nixosModules.lanSsh
        self.nixosModules.lanShareClient
        self.nixosModules.remoteDeskClient
        self.nixosModules.nixCacheClient
        self.nixosModules.nixLd
        self.nixosModules.tailscale
      ];

      networking.hostName = "Aurelius";
      home-manager.users.rebb = self.homeModules.aureliusHome;
      system.stateVersion = "26.05";
    };
}
