{ ... }:
{
  # Shared EFI laptop/desktop workstation defaults (systemd-boot, latest kernel,
  # user linger, Bluetooth, PipeWire, printing, power management).
  # Composes cleanly alongside desk or office without pulling core twice.
  flake.nixosModules.workstation =
    {
      config,
      pkgs,
      lib,
      ...
    }:
    {
      boot = {
        loader = {
          systemd-boot.enable = lib.mkDefault true;
          efi.canTouchEfiVariables = lib.mkDefault true;
        };
        kernelPackages = lib.mkDefault pkgs.linuxPackages_latest;
      };

      users.users.${config.denix.user}.linger = lib.mkDefault true;

      hardware.bluetooth = {
        enable = lib.mkDefault true;
        powerOnBoot = lib.mkDefault true;
      };

      services = {
        printing.enable = lib.mkDefault true;
        pulseaudio.enable = lib.mkDefault false;
        power-profiles-daemon.enable = lib.mkDefault true;
        upower.enable = lib.mkDefault true;
        pipewire = {
          enable = lib.mkDefault true;
          alsa.enable = lib.mkDefault true;
          pulse.enable = lib.mkDefault true;
        };
      };

      security.rtkit.enable = lib.mkDefault true;
    };
}
