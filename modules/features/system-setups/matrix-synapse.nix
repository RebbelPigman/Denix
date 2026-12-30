{ ... }:
{
  # Private Matrix homeserver for the Hermes girls: Synapse + PostgreSQL 17 on
  # loopback only (http://127.0.0.1:8008). No federation, no open registration,
  # no TLS, no firewall port. Other machines reach it through an SSH tunnel.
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

      # Also makes the /mnt/hdd directories: tmpfiles refuses them, because
      # /mnt/hdd belongs to ${user} and the children do not.
      secretsScript = pkgs.writeShellScript "matrix-synapse-secrets" ''
        set -euo pipefail
        umask 077
        install -d -m 0755 -o root -g root ${hddDir}
        install -d -m 0750 -o matrix-synapse -g matrix-synapse ${mediaDir}
        install -d -m 0700 -o root -g root ${backupDir}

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

      limit = per_second: burst_count: { inherit per_second burst_count; };
    in
    {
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
        extraConfigFiles = [ secretsFile ];
        settings = {
          server_name = "garden.internal";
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
    };
}
