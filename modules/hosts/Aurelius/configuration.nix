{ self, inputs, ... }: {

  flake.nixosModules.aureliusConfiguration = { pkgs, lib, ... }: {
    
# system module imports
    imports = [
      self.nixosModules.aureliusHardware
      self.nixosModules.myHomeManager
      self.nixosModules.desk
      self.nixosModules.niri
      self.nixosModules.lanSsh
      self.nixosModules.nixLd
    ];

# system specific configuration
    boot = {
      loader = {
        systemd-boot.enable = true;
        efi.canTouchEfiVariables = true;
      };
  	  kernelPackages = pkgs.linuxPackages_latest;
    };

    time.timeZone = "Africa/Johannesburg";

    i18n.defaultLocale = "en_ZA.UTF-8";

    networking.hostName = "Aurelius";

    # Login/SSH shell for rebb (HM catfish is config only; this wires PATH).
    programs.fish.enable = true;

    users.users.rebb = {
      isNormalUser = true;
      description = "rebb";
      extraGroups = [ "wheel" "networkmanager" ];
      shell = pkgs.fish;
      linger = true;
    };

    home-manager.users.rebb = self.homeModules.aureliusHome;
  
    system.stateVersion = "26.05";

	hardware.bluetooth = {
      enable = true;
	  powerOnBoot = true;
    };

    services = {
      printing.enable = true;
      pulseaudio.enable = false;
      power-profiles-daemon.enable = true;
      upower.enable = true;
      pipewire = {
        enable = true;
        alsa.enable = true;
        pulse.enable = true;
      };
    };

    security.rtkit.enable = true;
  };
}
