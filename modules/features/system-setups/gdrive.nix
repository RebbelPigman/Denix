{ ... }:
{
  # Google Drive via rclone FUSE mount on the HDD (/mnt/hdd/GDrive) with VFS
  # cache stored on the HDD (/mnt/hdd/.cache/rclone). Requires an authenticated
  # `gdrive` remote in ~/.config/rclone/rclone.conf (`rclone config`); until
  # present, ExecCondition skips the unit cleanly without failing activation.
  flake.nixosModules.gdrive =
    { config, pkgs, ... }:
    let
      user = config.denix.user;
      rcloneConf = "/home/${user}/.config/rclone/rclone.conf";
      mountPoint = "/mnt/hdd/GDrive";
      cacheDir = "/mnt/hdd/.cache/rclone";
      mountScript = pkgs.writeShellScript "rclone-gdrive-mount" ''
        export PATH="/run/wrappers/bin:${pkgs.fuse3}/bin:$PATH"
        exec ${pkgs.rclone}/bin/rclone mount gdrive: ${mountPoint} \
          --config ${rcloneConf} \
          --cache-dir ${cacheDir} \
          --allow-other \
          --vfs-cache-mode full \
          --vfs-cache-max-size 100G \
          --vfs-cache-max-age 72h \
          --dir-cache-time 5m \
          --poll-interval 1m \
          --umask 002
      '';
      reloadNfs = pkgs.writeShellScript "rclone-gdrive-reload-nfs" ''
        if ${pkgs.systemd}/bin/systemctl is-active -q nfs-server.service; then
          ${pkgs.nfs-utils}/bin/exportfs -ra
        fi
      '';
    in
    {
      environment.systemPackages = [ pkgs.rclone ];

      # Required for rclone `--allow-other` so kernel nfsd can export the FUSE mount.
      programs.fuse.userAllowOther = true;

      systemd.tmpfiles.rules = [
        "d ${mountPoint} 0755 ${user} users -"
        "d /mnt/hdd/.cache 0755 ${user} users -"
        "d ${cacheDir} 0755 ${user} users -"
      ];

      systemd.services.rclone-gdrive = {
        description = "rclone Google Drive mount (${mountPoint})";
        after = [
          "network-online.target"
          "mnt-hdd.mount"
        ];
        wants = [ "network-online.target" ];
        before = [ "nfs-server.service" ];
        wantedBy = [ "multi-user.target" ];
        unitConfig = {
          RequiresMountsFor = [ "/mnt/hdd" ];
        };
        serviceConfig = {
          Type = "notify";
          User = user;
          Group = "users";
          ExecCondition = "${pkgs.bash}/bin/bash -c '${pkgs.rclone}/bin/rclone --config ${rcloneConf} listremotes 2>/dev/null | ${pkgs.gnugrep}/bin/grep -qx gdrive:'";
          ExecStart = "${mountScript}";
          ExecStartPost = "+${reloadNfs}";
          ExecStop = "-/run/wrappers/bin/fusermount3 -u ${mountPoint}";
          Restart = "on-failure";
          RestartSec = "10s";
          TimeoutStopSec = "30s";
        };
      };
    };
}
