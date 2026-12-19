{ ... }:
{
  # NFSv4-only LAN share exporting /mnt/hdd/Share and /mnt/hdd/GDrive (TCP 2049).
  # Maps LAN clients to rebb:users (1000:100) so permissions match local and
  # rclone ownership. Keep /mnt/hdd/Dropbox unexported to avoid sync races.
  flake.nixosModules.lanShare =
    { config, ... }:
    let
      user = config.denix.user;
    in
    {
      systemd.tmpfiles.rules = [
        "d /mnt/hdd/Share 0755 ${user} users -"
        "d /mnt/hdd/Share/Videos 0755 ${user} users -"
        "d /mnt/hdd/Share/Wallpapers 0755 ${user} users -"
        "d /mnt/hdd/Share/Downloads 0755 ${user} users -"
        "d /mnt/hdd/GDrive 0755 ${user} users -"
      ];

      systemd.user.tmpfiles.rules = [
        "L+ %h/Share - - - - /mnt/hdd/Share"
        "L+ %h/Videos - - - - /mnt/hdd/Share/Videos"
        "L+ %h/Wallpapers - - - - /mnt/hdd/Share/Wallpapers"
        "L+ %h/Downloads - - - - /mnt/hdd/Share/Downloads"
      ];

      services.nfs.server = {
        enable = true;
        exports = ''
          /mnt/hdd/Share 192.168.0.0/16(rw,sync,no_subtree_check,all_squash,anonuid=1000,anongid=100,fsid=1)
          /mnt/hdd/GDrive 192.168.0.0/16(rw,sync,no_subtree_check,all_squash,anonuid=1000,anongid=100,fsid=2)
        '';
      };

      # NFSv4.1/4.2 only: single TCP 2049 port, no legacy rpcbind/statd/lockd firewall holes.
      services.nfs.settings.nfsd = {
        vers3 = false;
        vers4 = true;
        "vers4.0" = false;
        "vers4.1" = true;
        "vers4.2" = true;
      };

      systemd.services.nfs-server.unitConfig.RequiresMountsFor = [ "/mnt/hdd" ];

      networking.firewall.allowedTCPPorts = [ 2049 ];
    };

  # NFSv4.2 client automounting Unison's Share and GDrive exports under
  # /mnt/unison/{Share,GDrive}. Symlinks ~/Share, ~/Videos, ~/GDrive, and
  # ~/Documents to Unison (leaving ~/Wallpapers as the local git checkout).
  # Keeps ~/Downloads and ~/Pictures as local directories so browser downloads
  # and screenshots work off-LAN, with a 5-min rsync flusher moving settled
  # files onto Unison whenever unison.local:2049 is reachable.
  flake.nixosModules.lanShareClient =
    {
      config,
      pkgs,
      lib,
      ...
    }:
    let
      user = config.denix.user;
      nfsOpts = [
        "nfsvers=4.2"
        "proto=tcp"
        "soft"
        "timeo=50"
        "retrans=2"
        "_netdev"
        "nofail"
        "noauto"
        "x-systemd.automount"
        "x-systemd.idle-timeout=300"
        "x-systemd.mount-timeout=15"
      ];

      flushScript = pkgs.writers.writePython3Bin "denix-lan-share-flush" { } ''
        import os
        import socket
        import subprocess
        import sys
        import time
        from pathlib import Path

        RSYNC = "${lib.getExe pkgs.rsync}"
        HOST = "unison.local"
        PORT = 2049
        MIN_AGE_SECS = 30
        SKIP_SUFFIXES = (
            ".part",
            ".crdownload",
            ".tmp",
            ".swp",
            ".aria2",
            ".download",
        )
        SKIP_PREFIXES = (
            ".com.google.Chrome.",
            ".org.chromium.Chromium.",
        )


        def unison_reachable() -> bool:
            try:
                with socket.create_connection((HOST, PORT), timeout=2):
                    return True
            except OSError:
                return False


        def open_paths() -> set[str]:
            opened: set[str] = set()
            proc = Path("/proc")
            for pid_dir in proc.iterdir():
                if not pid_dir.name.isdigit():
                    continue
                fd_dir = pid_dir / "fd"
                try:
                    for fd in fd_dir.iterdir():
                        try:
                            opened.add(os.readlink(fd))
                        except OSError:
                            pass
                except OSError:
                    pass
            return opened


        def ready_files(src: Path, opened: set[str]) -> list[str]:
            cutoff = time.time() - MIN_AGE_SECS
            ready: list[str] = []
            for root, _, files in os.walk(src):
                for name in files:
                    if name.endswith(SKIP_SUFFIXES):
                        continue
                    if name.startswith(SKIP_PREFIXES):
                        continue
                    full = Path(root) / name
                    if full.is_symlink():
                        continue
                    try:
                        st = full.stat()
                    except OSError:
                        continue
                    if st.st_mtime > cutoff:
                        continue
                    if str(full.resolve()) in opened:
                        continue
                    ready.append(str(full.relative_to(src)))
            return ready


        def prune_empty_dirs(src: Path) -> None:
            for root, dirs, files in os.walk(src, topdown=False):
                p = Path(root)
                if p == src:
                    continue
                if not dirs and not files:
                    try:
                        p.rmdir()
                    except OSError:
                        pass


        def flush_pair(src: Path, dst: Path, opened: set[str]) -> None:
            if not src.exists() or src.is_symlink() or not src.is_dir():
                return
            files = ready_files(src, opened)
            if not files:
                return
            if not dst.is_dir():
                print(
                    f"flush: destination unavailable: {dst}",
                    file=sys.stderr,
                )
                return
            suffix = time.strftime(".aurelius-%Y%m%d-%H%M%S")
            payload = ("\0".join(files) + "\0").encode()
            res = subprocess.run(
                [
                    RSYNC,
                    "-a",
                    "--remove-source-files",
                    "--backup",
                    f"--suffix={suffix}",
                    "--from0",
                    "--files-from=-",
                    f"{src}/",
                    f"{dst}/",
                ],
                input=payload,
                check=False,
            )
            if res.returncode == 0:
                prune_empty_dirs(src)
            else:
                print(
                    f"flush: rsync failed ({res.returncode}) for {src}",
                    file=sys.stderr,
                )


        def main() -> None:
            if not unison_reachable():
                return
            home = Path.home()
            opened = open_paths()
            pairs = [
                (home / "Downloads", Path("/mnt/unison/Share/Downloads")),
                (home / "Pictures", Path("/mnt/unison/GDrive/Pictures")),
            ]
            for src, dst in pairs:
                flush_pair(src, dst, opened)


        if __name__ == "__main__":
            main()
      '';
    in
    {
      # Only create the parent /mnt/unison dir here — systemd-fstab-generator
      # creates the mountpoint subdirs itself. Listing autofs mountpoints in
      # tmpfiles triggers the NFS mount during systemd-tmpfiles-resetup and
      # breaks off-LAN rebuilds.
      systemd.tmpfiles.rules = [
        "d /mnt/unison 0755 root root -"
      ];

      fileSystems."/mnt/unison/Share" = {
        device = "unison.local:/mnt/hdd/Share";
        fsType = "nfs";
        options = nfsOpts;
      };

      fileSystems."/mnt/unison/GDrive" = {
        device = "unison.local:/mnt/hdd/GDrive";
        fsType = "nfs";
        options = nfsOpts;
      };

      systemd.user.tmpfiles.rules = [
        "L+ %h/Share - - - - /mnt/unison/Share"
        "L+ %h/Videos - - - - /mnt/unison/Share/Videos"
        "L+ %h/GDrive - - - - /mnt/unison/GDrive"
        "L+ %h/Documents - - - - /mnt/unison/GDrive/Documents"
        "d %h/Downloads 0755 - - -"
        "d %h/Pictures 0755 - - -"
      ];

      systemd.user.services.denix-lan-share-flush = {
        description = "Flush settled local Downloads and Pictures onto Unison NFS shares";
        after = [ "network-online.target" ];
        serviceConfig = {
          Type = "oneshot";
          ExecStart = lib.getExe flushScript;
        };
      };

      systemd.user.timers.denix-lan-share-flush = {
        description = "Periodic flush of local Downloads and Pictures onto Unison";
        wantedBy = [ "timers.target" ];
        timerConfig = {
          OnBootSec = "2m";
          OnUnitInactiveSec = "5m";
        };
      };
    };
}
