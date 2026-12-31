{ ... }:
{
  # Tailscale for hosts that do not run the Matrix reach module (Unison's
  # Tailscale lives in matrix-synapse.nix). tailnet reach + ssh by tailnet name.
  flake.nixosModules.tailscale =
    { pkgs, ... }:
    let
      loginScript = pkgs.writeShellScript "tailscale-login" ''
        set -euo pipefail
        export PATH=${pkgs.tailscale}/bin:${pkgs.jq}/bin:$PATH
        state="$(tailscale status --json 2>/dev/null | jq -r '.BackendState // ""' || true)"
        [ "$state" = Running ] && exit 0
        mkdir -p /var/lib/tailscale-login
        host="$(tr '[:upper:]' '[:lower:]' </etc/hostname | tr -d '[:space:]')"
        tailscale up --hostname="$host" --accept-dns=false --json > /var/lib/tailscale-login/up.log 2>&1 &
        pid=$!
        url=""
        for _ in $(seq 60); do
          url="$(jq -r 'select(.AuthURL != null) | .AuthURL' /var/lib/tailscale-login/up.log 2>/dev/null | tail -n 1 || true)"
          [ -z "$url" ] || break
          sleep 1
        done
        printf '%s\n' "$url" > /var/lib/tailscale-login/url.txt
        kill "$pid" 2>/dev/null || true
      '';
    in
    {
      services.tailscale.enable = true;
      # One-shot at boot (and on activation): if the node is not logged in,
      # runs tailscale up and writes the AuthURL to /var/lib/tailscale-login/url.txt.
      # The login completes in tailscaled when the link is clicked.
      systemd.services.tailscale-login = {
        description = "Tailscale login: write the AuthURL to /var/lib/tailscale-login/url.txt";
        after = [
          "network-online.target"
          "tailscaled.service"
        ];
        wants = [
          "network-online.target"
          "tailscaled.service"
        ];
        wantedBy = [ "multi-user.target" ];
        serviceConfig.Type = "oneshot";
        serviceConfig.ExecStart = loginScript;
      };
    };
}
