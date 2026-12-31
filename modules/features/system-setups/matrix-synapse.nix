{ ... }:
{
  # Private Matrix homeserver for the Hermes girls: Synapse + PostgreSQL 17 on
  # loopback only (http://127.0.0.1:8008). No federation, no open registration,
  # no TLS, no firewall port. Other machines reach it through an SSH tunnel, or
  # over the tailnet once Tailscale is logged in:
  #   https://<node>.<tailnet>.ts.net -> tailscale serve -> Nginx 127.0.0.1:8010
  #   -> Synapse 127.0.0.1:8008
  # The tailnet name is only known at runtime, so matrix-reach-apply.service
  # writes it to /var/lib/matrix-reach. matrix-reach-login.timer asks for the
  # login on Discord at 04:00 and 05:30 (metered window) until it is done, then
  # re-applies the reach at those times.
  # Import from the one host that runs it:
  #   self.nixosModules.matrixSynapse
  #
  # server_name is permanent: it is part of every user and room ID.
  #
  # Secrets never enter the store. matrix-synapse-secrets.service writes
  # /var/lib/matrix-synapse/secrets.yaml once, plus a copy of the registration
  # secret for denix.user in /var/lib/matrix-garden. The account script deletes
  # that copy, and it stays deleted: the unit does nothing once secrets.yaml
  # exists.
  flake.nixosModules.matrixSynapse =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      user = config.denix.user;
      db = "matrix-synapse"; # role and database; peer login needs the unix user's name
      dataDir = config.services.matrix-synapse.dataDir;
      secretsFile = "${dataDir}/secrets.yaml";
      hddDir = "/mnt/hdd/Matrix";
      mediaDir = "${hddDir}/media_store";
      backupDir = "${hddDir}/backups";
      copyDir = "/var/lib/matrix-garden";
      reachDir = "/var/lib/matrix-reach";
      wellKnownRoot = "${reachDir}/www";
      tailscalePkg = config.services.tailscale.package;

      # Also makes the /mnt/hdd directories: tmpfiles refuses them, because
      # /mnt/hdd belongs to ${user} and the children do not.
      secretsScript = pkgs.writeShellScript "matrix-synapse-secrets" ''
        set -euo pipefail
        umask 077
        install -d -m 0755 -o root -g root ${hddDir}
        install -d -m 0750 -o matrix-synapse -g matrix-synapse ${mediaDir}
        install -d -m 0700 -o root -g root ${backupDir}

        # Fallbacks until matrix-reach-apply knows the tailnet name: Synapse does
        # not start without its config file. Runs even when the secrets exist.
        # The umask above would hide these files from Synapse and Nginx.
        install -d -m 0755 -o root -g root ${reachDir} ${wellKnownRoot} \
          ${wellKnownRoot}/.well-known ${wellKnownRoot}/.well-known/matrix
        if [ ! -e ${reachDir}/synapse-reach.yaml ]; then
          printf 'public_baseurl: "http://127.0.0.1:8008/"\n' > ${reachDir}/synapse-reach.yaml
          chmod 0644 ${reachDir}/synapse-reach.yaml
        fi
        if [ ! -e ${wellKnownRoot}/.well-known/matrix/client ]; then
          printf '{}\n' > ${wellKnownRoot}/.well-known/matrix/client
          chmod 0644 ${wellKnownRoot}/.well-known/matrix/client
        fi

        [ -s ${secretsFile} ] && exit 0

        gen() { ${pkgs.openssl}/bin/openssl rand -hex 32; }
        registration="$(gen)"
        tmp="$(mktemp ${dataDir}/.secrets.XXXXXX)"
        {
          printf 'registration_shared_secret: "%s"\n' "$registration"
          printf 'macaroon_secret_key: "%s"\n' "$(gen)"
          printf 'form_secret: "%s"\n' "$(gen)"
        } > "$tmp"
        chown matrix-synapse:matrix-synapse "$tmp"

        install -d -m 0700 -o ${user} -g users ${copyDir}
        printf '%s\n' "$registration" > ${copyDir}/registration_shared_secret
        chown ${user}:users ${copyDir}/registration_shared_secret

        mv "$tmp" ${secretsFile}
      '';

      # Local only, so it may run outside the metered window.
      backupScript = pkgs.writeShellScript "matrix-synapse-backup" ''
        set -euo pipefail
        umask 077
        stamp="$(date +%Y%m%d-%H%M%S)"
        ${pkgs.util-linux}/bin/runuser -u postgres -- \
          ${config.services.postgresql.package}/bin/pg_dump -Fc ${db} > ${backupDir}/.partial
        mv ${backupDir}/.partial "${backupDir}/db-$stamp.dump"
        # Without these two the dump cannot be brought back as the same server.
        install -m 0600 ${config.services.matrix-synapse.settings.signing_key_path} ${secretsFile} ${backupDir}/
        find ${backupDir} -maxdepth 1 -name 'db-*.dump' -mtime +14 -delete
      '';

      reachPath = "${
        lib.makeBinPath [
          pkgs.coreutils
          pkgs.gnugrep
          pkgs.gnused
          pkgs.jq
          pkgs.systemd
          pkgs.util-linux
        ]
      }:${tailscalePkg}/bin";

      # Points Synapse, .well-known and `tailscale serve` at this node's tailnet
      # name. Does nothing until Tailscale is logged in.
      reachApply = pkgs.writeShellScript "matrix-reach-apply" ''
        set -euo pipefail
        export PATH=${reachPath}

        status="$(${tailscalePkg}/bin/tailscale status --json 2>/dev/null || true)"
        [ -n "$status" ] || exit 0
        state="$(printf '%s' "$status" | jq -r '.BackendState // ""')"
        [ "$state" = Running ] || exit 0

        dns="$(printf '%s' "$status" | jq -r '.Self.DNSName // ""' | sed 's/\.$//')"
        if [ -z "$dns" ]; then
          echo "Tailscale is running but has no MagicDNS name" >&2
          exit 1
        fi
        url="https://$dns"

        install -d -m 0755 ${reachDir} ${wellKnownRoot}/.well-known/matrix

        yaml="public_baseurl: \"$url/\""
        if [ "$(cat ${reachDir}/synapse-reach.yaml 2>/dev/null || true)" != "$yaml" ]; then
          printf '%s\n' "$yaml" > ${reachDir}/synapse-reach.yaml
          chmod 0644 ${reachDir}/synapse-reach.yaml
          systemctl restart matrix-synapse.service || true
        fi

        printf '{"m.homeserver":{"base_url":"%s/"}}\n' "$url" > ${wellKnownRoot}/.well-known/matrix/client
        chmod 0644 ${wellKnownRoot}/.well-known/matrix/client

        timeout 15 tailscale serve reset >/dev/null 2>&1 || true
        # When Serve or HTTPS is off for the tailnet, this waits for someone to
        # enable it. The limit keeps that from holding up multi-user.target.
        serve_ok=0
        if timeout 60 tailscale serve --bg --https=443 --yes "http://127.0.0.1:8010"; then
          serve_ok=1
        fi

        # Announce the URL only once Serve answers on it.
        if [ "$serve_ok" = 1 ] && [ "$(cat ${reachDir}/matrix-url 2>/dev/null || true)" != "$url" ]; then
          printf '%s\n' "$url" > ${reachDir}/matrix-url
          msg="<@348708211488194572> Matrix reach is live: $url/ — in Element X: Change server to that URL, username rebb, password from ~/.config/matrix-garden/rebb.env on Unison. Phone also needs Tailscale app signed into the same tailnet."
          runuser -u rebb -- env HOME=/home/rebb HERMES_HOME=/home/rebb/Hermes XDG_RUNTIME_DIR=/run/user/1000 PATH=/etc/profiles/per-user/rebb/bin:/run/current-system/sw/bin:/run/wrappers/bin /etc/profiles/per-user/rebb/bin/hermes -p eta send --to discord:eta --json "$msg" >/dev/null 2>&1 || true
        fi
      '';

      # Posts the Tailscale login link to Discord, waits for the login, then
      # applies the reach. Once logged in it only re-applies the reach, which
      # retries a Serve that failed earlier.
      reachLogin = pkgs.writeShellScript "matrix-reach-login" ''
        set -euo pipefail
        export PATH=${reachPath}

        backendState() {
          { ${tailscalePkg}/bin/tailscale status --json 2>/dev/null || true; } | jq -r '.BackendState // ""'
        }

        if [ "$(backendState)" = Running ]; then
          exec ${reachApply}
        fi

        mkdir -p ${reachDir}
        log=${reachDir}/login.log
        : > "$log"
        ${tailscalePkg}/bin/tailscale up --hostname=unison --accept-dns=false --json > "$log" 2> "${reachDir}/login.err" &
        pid=$!

        url=""
        for _ in $(seq 60); do
          url="$(jq -r 'select(.AuthURL != null) | .AuthURL' "$log" 2>/dev/null | tail -n 1 || true)"
          [ -z "$url" ] || break
          sleep 1
        done

        if [ -n "$url" ]; then
          printf '%s\n' "$url" > ${reachDir}/login-url.txt
          msg="<@348708211488194572> Matrix reach: Unison needs Tailscale login. Click: $url — if the link does not go live after login, enable MagicDNS and HTTPS Serve in the Tailscale admin console."
          runuser -u rebb -- env HOME=/home/rebb HERMES_HOME=/home/rebb/Hermes XDG_RUNTIME_DIR=/run/user/1000 PATH=/etc/profiles/per-user/rebb/bin:/run/current-system/sw/bin:/run/wrappers/bin /etc/profiles/per-user/rebb/bin/hermes -p eta send --to discord:eta --json "$msg" >/dev/null 2>&1 || true
        fi

        wait "$pid" || true

        [ "$(backendState)" = Running ] || exit 0
        exec ${reachApply}
      '';

      limit = per_second: burst_count: { inherit per_second burst_count; };
    in
    {
      services.tailscale.enable = true;

      # Loopback only: `tailscale serve` terminates TLS and forwards here.
      services.nginx = {
        enable = true;
        virtualHosts."matrix-reach" = {
          listen = [
            {
              addr = "127.0.0.1";
              port = 8010;
              ssl = false;
            }
          ];
          serverName = "_";
          # Just above Synapse's max_upload_size.
          extraConfig = "client_max_body_size 55M;";
          locations = {
            "= /.well-known/matrix/client" = {
              root = wellKnownRoot;
              extraConfig = ''
                default_type application/json;
                add_header Access-Control-Allow-Origin "*";
                add_header Access-Control-Allow-Methods "GET, OPTIONS";
              '';
            };
            "/" = {
              proxyPass = "http://127.0.0.1:8008";
              proxyWebsockets = true;
              extraConfig = ''
                proxy_set_header Host $host;
                proxy_set_header X-Real-IP $remote_addr;
                proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
                proxy_set_header X-Forwarded-Proto $scheme;
                proxy_read_timeout 3600s;
                proxy_buffering off;
              '';
            };
          };
        };
      };

      services.postgresql = {
        enable = true;
        # Pinned: a new major version cannot open the old cluster.
        package = pkgs.postgresql_17;
        # Runs once, on an empty cluster. Synapse refuses any locale but C.
        initialScript = pkgs.writeText "matrix-synapse-init.sql" ''
          CREATE ROLE "${db}" WITH LOGIN;
          CREATE DATABASE "${db}" WITH OWNER "${db}"
            TEMPLATE template0
            ENCODING 'UTF8'
            LC_COLLATE = 'C'
            LC_CTYPE = 'C';
        '';
      };

      services.matrix-synapse = {
        enable = true;
        # Later files win, so the reach file stays last.
        extraConfigFiles = [
          secretsFile
          "${reachDir}/synapse-reach.yaml"
        ];
        settings = {
          server_name = "garden.internal";
          # Before the Tailscale login only: /var/lib/matrix-reach/synapse-reach.yaml
          # overrides it at runtime.
          public_baseurl = "http://127.0.0.1:8008/";
          report_stats = false;

          listeners = [
            {
              port = 8008;
              bind_addresses = [ "127.0.0.1" ];
              type = "http";
              tls = false;
              x_forwarded = false;
              resources = [
                {
                  names = [ "client" ];
                  compress = true;
                }
              ];
            }
          ];

          enable_registration = false;
          federation_domain_whitelist = [ ];
          trusted_key_servers = [ ];
          suppress_key_server_warning = true;

          database = {
            name = "psycopg2";
            args = {
              user = db;
              database = db;
            };
          };

          # Hermes expects the older room IDs that end in :server_name.
          default_room_version = "11";
          encryption_enabled_by_default_for_room_type = "off";

          media_store_path = mediaDir;
          max_upload_size = "50M";
          url_preview_enabled = false;

          # Everyone here is local. The defaults block the account script and
          # slow down long replies.
          rc_message = limit 20 100;
          rc_login = {
            address = limit 10 100;
            account = limit 10 100;
            failed_attempts = limit 0.2 10;
          };
          rc_joins = {
            local = limit 10 100;
            remote = limit 10 100;
          };
          rc_invites = {
            per_room = limit 10 100;
            per_user = limit 10 100;
            per_issuer = limit 10 100;
          };
          rc_room_creation = limit 10 100;
        };
      };

      systemd.services.matrix-synapse-secrets = {
        description = "Create the Matrix server's secrets and HDD directories";
        requiredBy = [ "matrix-synapse.service" ];
        before = [ "matrix-synapse.service" ];
        unitConfig.RequiresMountsFor = [ "/mnt/hdd" ];
        path = [ pkgs.coreutils ];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          ExecStart = secretsScript;
        };
      };

      systemd.services.matrix-synapse.unitConfig.RequiresMountsFor = [ "/mnt/hdd" ];

      systemd.services.matrix-synapse-backup = {
        description = "Dump the Matrix database and copy its keys to the HDD";
        after = [
          "matrix-synapse.service"
          "postgresql.service"
        ];
        requisite = [ "postgresql.service" ];
        unitConfig.RequiresMountsFor = [ "/mnt/hdd" ];
        path = [
          pkgs.coreutils
          pkgs.findutils
        ];
        serviceConfig = {
          Type = "oneshot";
          ExecStart = backupScript;
        };
      };

      systemd.timers.matrix-synapse-backup = {
        description = "Daily Matrix backup";
        wantedBy = [ "timers.target" ];
        timerConfig = {
          OnCalendar = "*-*-* 04:15:00";
          Persistent = true;
        };
      };

      systemd.services.matrix-reach-apply = {
        description = "Publish the Matrix server on the tailnet";
        after = [
          "network-online.target"
          "tailscaled.service"
          "matrix-synapse.service"
        ];
        wants = [
          "network-online.target"
          "tailscaled.service"
        ];
        wantedBy = [ "multi-user.target" ];
        serviceConfig = {
          Type = "oneshot";
          ExecStart = reachApply;
        };
      };

      systemd.services.matrix-reach-login = {
        description = "Prompt Tailscale login for Matrix reach";
        after = [
          "network-online.target"
          "tailscaled.service"
        ];
        wants = [
          "network-online.target"
          "tailscaled.service"
        ];
        serviceConfig = {
          Type = "oneshot";
          # Ends an unanswered 04:00 prompt before the 05:30 one.
          TimeoutStartSec = "3500s";
          ExecStart = reachLogin;
        };
      };

      # Not persistent: a missed prompt must not fire outside the metered window.
      systemd.timers.matrix-reach-login = {
        description = "Morning Tailscale login prompt for Matrix reach";
        wantedBy = [ "timers.target" ];
        timerConfig = {
          OnCalendar = [
            "*-*-* 04:00:00"
            "*-*-* 05:30:00"
          ];
          Persistent = false;
          # Also prompt once when the timer is (re)started, so activating the
          # config or rebooting does not wait for 04:00 to ask for login.
          OnActiveSec = "5s";
        };
      };
    };
}
