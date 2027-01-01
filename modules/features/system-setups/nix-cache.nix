{ ... }:
let
  port = 5000;
  # Same name as the /etc/hosts pin in lan-ssh.nix.
  unisonHost = "unison.sokoke-saurolophus.ts.net";
in
{
  # Signed binary cache of Unison's store (harmonia), for the tailnet only.
  # The signing key stays off-repo; its public half is in nixCacheClient below.
  flake.nixosModules.nixCache =
    { config, ... }:
    {
      services.harmonia.cache = {
        enable = true;
        # A string, not a path literal: systemd loads the key at runtime
        # (LoadCredential), so it never enters the store.
        signKeyPaths = [ "/home/${config.denix.user}/.local/share/harmonia/sign.key" ];
        # Nix asks the lowest priority number first, whatever the order in
        # nix.conf. Must stay below cache.nixos.org (40); harmonia defaults to 50.
        settings.priority = 30;
      };

      # The socket binds all interfaces ([::]:5000); this rule is what keeps it
      # tailnet-only. Never add the port to the global allowedTCPPorts.
      networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ port ];
    };

  # Ask Unison's cache first, then the usual caches. Needs lanSsh (ts.net name
  # in /etc/hosts) and Tailscale up; without them Nix skips to the next cache.
  flake.nixosModules.nixCacheClient =
    { lib, ... }:
    {
      nix.settings = {
        extra-substituters = [ "http://${unisonHost}:${toString port}" ];
        extra-trusted-public-keys = [
          "unison-garden-1:gqzQC+HbiVTFocLCXoLuiC6Oww0uTcq1BTKjBUKZNkM="
        ];
        # Give up on an unreachable Unison quickly. Overrides core's 30 s and
        # applies to every cache and download: Nix has no per-cache timeout.
        connect-timeout = lib.mkForce 2;
      };
    };
}
