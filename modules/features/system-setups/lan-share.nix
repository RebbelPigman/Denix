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
}
