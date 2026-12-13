{ self, inputs, ... }: {
  # LAN SSH client: Host blocks for Unison <-> Aurelius <-> Acetus.
  # Import from each host home:
  #   self.homeModules.lanSshClient
  # Private key stays ~/.ssh/id_ed25519_lan (not this repo).
  # Aurelius-only remote dashboard tunnel:
  #   self.homeModules.hermesRemoteWebui
  flake.homeModules.lanSshClient =
    { config, ... }:
    {
      programs.ssh = {
        enable = true;
        # Drop HM's legacy "*" defaults. They restate OpenSSH's own defaults.
        enableDefaultConfig = false;
        # Upstream ssh_config(5) directive names.
        settings = {
          acetus = {
            header = "Host Acetus acetus Acetus.local";
            HostName = "Acetus.local";
            User = config.home.username;
            IdentityFile = "~/.ssh/id_ed25519_lan";
            IdentitiesOnly = true;
            StrictHostKeyChecking = "accept-new";
          };
          aurelius = {
            header = "Host Aurelius aurelius Aurelius.local";
            HostName = "Aurelius.local";
            User = config.home.username;
            IdentityFile = "~/.ssh/id_ed25519_lan";
            IdentitiesOnly = true;
            StrictHostKeyChecking = "accept-new";
          };
          unison = {
            header = "Host Unison unison Unison.local";
            HostName = "Unison.local";
            User = config.home.username;
            IdentityFile = "~/.ssh/id_ed25519_lan";
            IdentitiesOnly = true;
            StrictHostKeyChecking = "accept-new";
          };
        };
      };
    };

  # Open Unison's Hermes dashboard (127.0.0.1:9119) from Aurelius via SSH -L.
  # Hermes stays on Unison. Import only on aureliusHome.
  flake.homeModules.hermesRemoteWebui =
    {
      pkgs,
      config,
      ...
    }:
    let
      dashPort = 9119;
    in
    {
      imports = [
        (self.lib.mkHermesDashboard {
          binName = "hermes-remote-dashboard";
          appName = "hermes-remote";
          desktopName = "Hermes (Unison)";
          comment = "Unison Hermes dashboard via SSH tunnel";
          unit = "hermes-webui-tunnel.service";
          port = dashPort;
        })
      ];

      systemd.user.services.hermes-webui-tunnel = {
        Unit = {
          Description = "SSH tunnel to Unison Hermes dashboard :${toString dashPort}";
          After = [
            "network-online.target"
            "default.target"
          ];
          Wants = [ "network-online.target" ];
        };
        Service = {
          # -N: no remote shell. ExitOnForwardFailure so a dead bind restarts the unit.
          # -F user config: system ssh_config Includes a nobody-owned nix-store file.
          ExecStart = "${pkgs.openssh}/bin/ssh -F ${config.home.homeDirectory}/.ssh/config -N -o BatchMode=yes -o IdentitiesOnly=yes -o ExitOnForwardFailure=yes -o ServerAliveInterval=30 -o ServerAliveCountMax=3 -L ${toString dashPort}:127.0.0.1:${toString dashPort} Unison";
          Restart = "on-failure";
          RestartSec = "5s";
        };
        Install.WantedBy = [ "default.target" ];
      };
    };
}
