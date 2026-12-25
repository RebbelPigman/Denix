{ ... }:
{
  # Local two-way mirror of Google Drive on the HDD (/mnt/hdd/GDrive) synced
  # via `rclone bisync` every 5 minutes inside the metered 00:00–06:00 window
  # only (no boot or Persistent catch-up). Requires an authenticated `gdrive`
  # remote in ~/.config/rclone/rclone.conf (`rclone config`); until present,
  # ExecCondition skips the unit cleanly without failing activation.
  flake.nixosModules.gdrive =
    { config, pkgs, ... }:
    let
      user = config.denix.user;
      rcloneConf = "/home/${user}/.config/rclone/rclone.conf";
      localDir = "/mnt/hdd/GDrive";
      workDir = "/mnt/hdd/.cache/rclone/bisync";
      bisyncScript = pkgs.writeShellScript "rclone-gdrive-bisync" ''
        set -euo pipefail
        common=(
          --config ${rcloneConf}
          --workdir ${workDir}
          --drive-skip-gdocs
          --create-empty-src-dirs
          --resilient
          --recover
          --max-lock 30m
          --conflict-resolve newer
          --conflict-loser num
          --fast-list
          --transfers 8
          --checkers 16
        )
        # First run seeds from gdrive: (path2) so an empty local dir never deletes cloud files.
        shopt -s nullglob
        lst=("${workDir}"/*.lst)
        if (( ''${#lst[@]} == 0 )); then
          exec ${pkgs.rclone}/bin/rclone bisync ${localDir} gdrive: \
            "''${common[@]}" \
            --resync \
            --resync-mode path2
        fi
        exec ${pkgs.rclone}/bin/rclone bisync ${localDir} gdrive: "''${common[@]}"
      '';
    in
    {
      environment.systemPackages = [ pkgs.rclone ];

      systemd.tmpfiles.rules = [
        "d ${localDir} 0755 ${user} users -"
        "d ${localDir}/Documents 0755 ${user} users -"
        "d ${localDir}/Pictures 0755 ${user} users -"
        "d /mnt/hdd/.cache 0755 ${user} users -"
        "d /mnt/hdd/.cache/rclone 0755 ${user} users -"
        "d ${workDir} 0755 ${user} users -"
      ];

      systemd.user.tmpfiles.rules = [
        "L+ %h/GDrive - - - - ${localDir}"
        "L+ %h/Documents - - - - ${localDir}/Documents"
        "L+ %h/Pictures - - - - ${localDir}/Pictures"
      ];

      systemd.services.rclone-gdrive-bisync = {
        description = "rclone Google Drive two-way sync (${localDir})";
        after = [
          "network-online.target"
          "mnt-hdd.mount"
        ];
        wants = [ "network-online.target" ];
        unitConfig = {
          RequiresMountsFor = [ "/mnt/hdd" ];
        };
        serviceConfig = {
          Type = "oneshot";
          User = user;
          Group = "users";
          ExecCondition = "${pkgs.bash}/bin/bash -c '${pkgs.rclone}/bin/rclone --config ${rcloneConf} listremotes 2>/dev/null | ${pkgs.gnugrep}/bin/grep -qx gdrive:'";
          ExecStart = "${bisyncScript}";
        };
      };

      systemd.timers.rclone-gdrive-bisync = {
        description = "rclone Google Drive bisync every 5 min, 00:00–06:00 metered window (${localDir})";
        wantedBy = [ "timers.target" ];
        timerConfig = {
          OnCalendar = "*-*-* 00..05:00/5:00";
          Persistent = false;
        };
      };
    };
}
