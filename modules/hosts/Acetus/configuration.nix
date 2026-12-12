{ self, inputs, ... }: {

  flake.nixosModules.acetusConfiguration = { lib, pkgs, ... }: {

  imports =
    [
      # ./hardware-configuration.nix  # generated
      self.nixosModules.acetusHardware
      self.nixosModules.core
      self.nixosModules.myHomeManager
      self.nixosModules.lanSsh
    ];

    boot.loader.grub = {  # legacy boot
      enable = true;
      device = "/dev/sda";
    };

    networking.hostName = "Acetus";  # device host name

    time.timeZone = "Africa/Johannesburg";

    # Login/SSH shell for rebb.
    programs.fish.enable = true;

    users.users.rebb = {  # username
      isNormalUser = true;
      extraGroups = [ "wheel" "networkmanager" ]; # sudo & network manager
      shell = pkgs.fish;
    };

    home-manager.users.rebb = self.homeModules.acetusHome;

    system.stateVersion = "25.11"; # initial inatalation version
  };
}

