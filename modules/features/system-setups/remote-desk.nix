{ ... }:
let
  # Shipped by Plasma (krdp). Started and stopped by the client launcher only.
  krdpUnit = "app-org.kde.krdpserver.service";
  port = 3389;
  # Same name and address as the /etc/hosts pin in lan-ssh.nix.
  unisonHost = "unison.sokoke-saurolophus.ts.net";
  unisonIp = "100.108.173.102";
in
{
  # On-demand RDP view of the live Plasma session (KRdp), for finishing website
  # sign-ins in Unison's own browser while away. Needs nixosModules.plasma.
  # The server never starts at login: NixOS ignores the packaged unit's
  # [Install] section and nothing here sets wantedBy. Keep it that way.
  flake.nixosModules.remoteDesk =
    { config, ... }:
    {
      # Tailnet only. Never add this port to the global allowedTCPPorts.
      networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ port ];

      home-manager.users.${config.denix.user} =
        {
          config,
          lib,
          pkgs,
          ...
        }:
        let
          certDir = "${config.home.homeDirectory}/.local/share/krdp";
          cert = "${certDir}/server.crt";
          key = "${certDir}/server.key";
        in
        {
          # Written through plasma-manager so krdpserverrc stays a writable file.
          programs.plasma.configFile.krdpserverrc.General = {
            ListenPort = port;
            # KRdp refuses to start with empty paths, even with
            # AutogenerateCertificates on. The pair comes from krdpCert below.
            AutogenerateCertificates = false;
            Certificate = cert;
            CertificateKey = key;
            # Log in with the system password (PAM). KRdp's own user list lives
            # in KWallet, which stays locked under ly autologin.
            SystemUserEnabled = true;
            # Mirror the running session instead of taking it over.
            ExclusiveMode = false;
            Autostart = false;
          };

          # Made once at runtime, so the key never enters the store. Kept across
          # rebuilds because the client pins the cert on first use (/cert:tofu).
          home.activation.krdpCert = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
            if [[ ! -s "${cert}" || ! -s "${key}" ]]; then
              (
                umask 077
                run ${pkgs.coreutils}/bin/install -d -m 0700 "${certDir}"
                run ${pkgs.openssl}/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 3650 \
                  -subj "/CN=${unisonHost}" \
                  -addext "subjectAltName=DNS:${unisonHost},IP:${unisonIp}" \
                  -keyout "${key}" -out "${cert}"
                run ${pkgs.coreutils}/bin/chmod 600 "${key}"
                run ${pkgs.coreutils}/bin/chmod 644 "${cert}"
              )
            fi
          '';
        };
    };

  # FreeRDP client plus the `unison-desk` launcher: starts KRdp on Unison over
  # SSH, opens the desktop, and stops KRdp again when the window closes.
  # Needs lanSsh (ts.net name in /etc/hosts) and homeModules.lanSshClient.
  flake.nixosModules.remoteDeskClient =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      unisonDesk = pkgs.writeShellApplication {
        name = "unison-desk";
        runtimeInputs = [
          pkgs.freerdp
          pkgs.openssh
        ];
        text = ''
          # -F user config: system ssh_config includes a nobody-owned store file.
          unison=(ssh -F "$HOME/.ssh/config" -o BatchMode=yes -o ConnectTimeout=10 -o ServerAliveInterval=5 -o ServerAliveCountMax=2 Unison)

          "''${unison[@]}" 'systemctl --user start ${krdpUnit}'

          # The unit is Type=exec: "started" does not mean it listens yet.
          if ! "''${unison[@]}" 'for _ in {1..30}; do ss -Hltn sport = :${toString port} | grep -q . && exit 0; systemctl --user is-active --quiet ${krdpUnit} || exit 1; sleep 0.5; done; exit 1'; then
            echo "unison-desk: KRdp is not listening on port ${toString port}" >&2
            "''${unison[@]}" "systemctl --user stop ${krdpUnit}" || true
            exit 1
          fi

          # Only after a successful start: stop KRdp when the window closes.
          trap '"''${unison[@]}" "systemctl --user stop ${krdpUnit}" || true' EXIT

          # No /p: the client asks for the password itself. Not exec, so the
          # trap above still runs when the client exits.
          SDL_VIDEODRIVER=wayland sdl-freerdp \
            /v:${unisonHost}:${toString port} \
            /u:${config.denix.user} \
            /cert:tofu \
            +clipboard \
            +auto-reconnect \
            -grab-keyboard
        '';
      };

      desktopItem = pkgs.makeDesktopItem {
        name = "unison-desk";
        desktopName = "Unison Desktop";
        genericName = "Remote Desktop";
        comment = "View and control Unison's Plasma desktop over the tailnet";
        exec = lib.getExe unisonDesk;
        icon = "preferences-desktop-remote-desktop";
        categories = [
          "Network"
          "RemoteAccess"
        ];
      };
    in
    {
      environment.systemPackages = [
        pkgs.freerdp
        unisonDesk
        desktopItem
      ];
    };
}
