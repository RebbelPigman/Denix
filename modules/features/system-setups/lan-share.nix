{ ... }:
{
  # NFSv4-only share exporting /mnt/hdd/Share and /mnt/hdd/GDrive (TCP 2049).
  # Maps LAN and tailnet clients to rebb:users (1000:100) so permissions match
  # local and rclone ownership. Keep /mnt/hdd/Dropbox unexported to avoid sync races.
  flake.nixosModules.lanShare =
    { config, ... }:
    let
      user = config.denix.user;
      exportOpts = "rw,sync,no_subtree_check,all_squash,anonuid=1000,anongid=100";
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
        # LAN clients (192.168.0.0/16) and tailnet clients (100.64.0.0/10).
        exports = ''
          /mnt/hdd/Share 192.168.0.0/16(${exportOpts},fsid=1) 100.64.0.0/10(${exportOpts},fsid=1)
          /mnt/hdd/GDrive 192.168.0.0/16(${exportOpts},fsid=2) 100.64.0.0/10(${exportOpts},fsid=2)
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
  # /mnt/unison/{Share,GDrive}. Mounts go over the tailnet so they work on the
  # LAN and away from it; Unison's tailnet IP is pinned in /etc/hosts by lanSsh
  # because both hosts run Tailscale with --accept-dns=false and the ts.net name
  # does not resolve by MagicDNS. Symlinks ~/Share, ~/Videos, ~/GDrive,
  # ~/Documents, ~/Downloads and ~/Pictures to the shares; ~/Wallpapers stays the
  # local git checkout.
  flake.nixosModules.lanShareClient =
    { ... }:
    let
      unisonHost = "unison.sokoke-saurolophus.ts.net";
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
        device = "${unisonHost}:/mnt/hdd/Share";
        fsType = "nfs";
        options = nfsOpts;
      };

      fileSystems."/mnt/unison/GDrive" = {
        device = "${unisonHost}:/mnt/hdd/GDrive";
        fsType = "nfs";
        options = nfsOpts;
      };

      systemd.user.tmpfiles.rules = [
        "L+ %h/Share - - - - /mnt/unison/Share"
        "L+ %h/Videos - - - - /mnt/unison/Share/Videos"
        "L+ %h/GDrive - - - - /mnt/unison/GDrive"
        "L+ %h/Documents - - - - /mnt/unison/GDrive/Documents"
        "L+ %h/Downloads - - - - /mnt/unison/Share/Downloads"
        "L+ %h/Pictures - - - - /mnt/unison/GDrive/Pictures"
      ];
    };
}
