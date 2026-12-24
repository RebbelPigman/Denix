{ ... }: {
  # RAPL: Intel powercap `energy_uj` is 0400 root-only since CVE-2020-8694
  # (PLATYPUS side channel). That leaves unprivileged power monitors (Eta's
  # Unison health report, btop) at zero watts on AC. This opens only the
  # energy counter, read-only (0444), never the writable limits: a udev rule
  # for every boot and a oneshot service so a switch activates it at once.
  flake.nixosModules.raplReadable =
    { pkgs, ... }:
    {
      services.udev.extraRules = ''
        ACTION=="add|change", SUBSYSTEM=="powercap", KERNEL=="intel-rapl:*", TEST=="energy_uj", RUN+="${pkgs.coreutils}/bin/chmod 0444 /sys/class/powercap/%k/energy_uj"
      '';

      systemd.services.rapl-readable = {
        description = "Make Intel RAPL energy counters world-readable";
        wantedBy = [ "multi-user.target" ];
        after = [ "systemd-udevd.service" ];
        unitConfig.ConditionPathExists = "/sys/class/powercap/intel-rapl:0/energy_uj";
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          ExecStart = "${pkgs.coreutils}/bin/chmod 0444 /sys/class/powercap/intel-rapl:0/energy_uj";
        };
      };
    };
}
