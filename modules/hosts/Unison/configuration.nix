{ self, ... }:
{
  flake.nixosModules.unisonConfiguration =
    { lib, ... }:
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
        self.nixosModules.remoteDesk
        self.nixosModules.nixCache
        self.nixosModules.raplReadable
        self.nixosModules.matrixSynapse
      ];

      networking = {
        hostName = "Unison";
        nameservers = [
          "1.1.1.1"
          "8.8.8.8"
        ];
        networkmanager.dns = "none";
      };
      # Metered internet (Rebb, 2026-12-25, until further notice): periodic
      # network jobs run only 00:00–06:00 SAST, with no catch-up outside it.
      systemd.timers.denix-weekly-switch = {
        description = lib.mkForce "Sunday 02:00 SAST Denix switch and 30d GC (Unison metered window)";
        timerConfig = {
          OnCalendar = lib.mkForce "Sun 02:00:00";
          Persistent = lib.mkForce false;
        };
      };
      # Package-provided unit: the empty entry resets upstream's OnCalendar in
      # the drop-in, otherwise the hourly schedule would still fire.
      systemd.timers.fwupd-refresh.timerConfig = {
        OnCalendar = lib.mkForce [
          ""
          "*-*-* 03:00:00"
        ];
        RandomizedDelaySec = lib.mkForce "0";
        Persistent = lib.mkForce false;
      };
      home-manager.users.rebb = self.homeModules.unisonHome;
      system.stateVersion = "26.05";
    };
}
