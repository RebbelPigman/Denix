{ self, inputs, ... }: {
  # Hermes Agent + SuperGrok OAuth. Grok Bot + Claude Code are homeModules.agents, imported here.
  # Import once from a host home module (unisonHome):
  #   imports = [ self.homeModules.catfish self.homeModules.hermes ];
  # Do not also import agents. This module already pulls it in.
  # Do not also add this to home-manager.sharedModules.
  # Limp-mode user timers live here (19:00 on / 07:00 off, Persistent=false).
  #
  # Host NixOS module still needs:
  #   users.users.rebb.linger = true;
  # Home Manager cannot enable linger. Without it these units die at logout.
  #
  # After the first switch, as rebb:
  #   hermes auth add xai-oauth
  # Dashboard:  http://127.0.0.1:9119  (hermes dashboard --no-open)
  # Agent API:  http://127.0.0.1:8642/v1  (needs API_SERVER_KEY in ~/Hermes/secrets.env)
  #
  # denix-rebuild overrides the hermes-agent input to github:NousResearch/hermes-agent
  # so each system rebuild evaluates upstream HEAD. flake.lock is the test/eval pin.
  #
  # The upstream HM module always writes terminal.cwd = workingDirectory
  # (default: $HOME). An absolute cwd wins over the directory you launched
  # `hermes` from. "." is the documented placeholder for "use launch dir"
  # on the local CLI/TUI. systemd WorkingDirectory stays $HOME so the
  # gateway unit still has an absolute path.
  # Shared Home Manager helper for Hermes qute-app dashboard launchers
  # (used by both homeModules.hermes and homeModules.hermesRemoteWebui).
  flake.lib.mkHermesDashboard =
    {
      binName,
      appName,
      desktopName,
      comment,
      unit,
      port ? 9119,
    }:
    { pkgs, lib, ... }:
    let
      quteApp = lib.getExe self.packages.${pkgs.stdenv.hostPlatform.system}.quteApp;
      launcher = pkgs.writeShellApplication {
        name = binName;
        runtimeInputs = [
          pkgs.systemd
          pkgs.coreutils
        ];
        text = ''
          systemctl --user start ${lib.escapeShellArg unit} || true
          i=0
          while [ "$i" -lt 50 ]; do
            if (echo >/dev/tcp/127.0.0.1/${toString port}) >/dev/null 2>&1; then
              break
            fi
            i=$((i + 1))
            sleep 0.2
          done
          exec ${quteApp} ${lib.escapeShellArg appName} http://127.0.0.1:${toString port}
        '';
      };
      icon = pkgs.writeText "${appName}.svg" ''
        <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64">
          <rect width="64" height="64" rx="12" fill="#1B1B2F"/>
          <path d="M16 44 L32 12 L48 44" fill="none" stroke="#C9A227" stroke-width="4" stroke-linejoin="round"/>
          <circle cx="32" cy="48" r="5" fill="#C9A227"/>
        </svg>
      '';
    in
    {
      home.packages = [ launcher ];

      xdg.dataFile."icons/hicolor/scalable/apps/${appName}.svg".source = icon;

      xdg.desktopEntries.${appName} = {
        name = desktopName;
        genericName = "Agent";
        inherit comment;
        exec = lib.getExe launcher;
        icon = appName;
        terminal = false;
        categories = [
          "Development"
          "Network"
        ];
        startupNotify = true;
      };
    };

  flake.homeModules.hermes =
    {
      pkgs,
      config,
      lib,
      inputs,
      ...
    }:
    let
      system = pkgs.stdenv.hostPlatform.system;
      hermesPkg = inputs.hermes-agent.packages.${system}.default;
      hermesHome = "${config.home.homeDirectory}/Hermes";
      secretsEnv = "${hermesHome}/secrets.env";
      apiPort = 8642;
      proxyPort = 8645;
      dashPort = 9119;
      # Managed scope: hermes_cli.managed_scope deep-merges this over every
      # profile's config.yaml, per leaf, even when the profile key is absent.
      # Profile files must not carry their own agent.reasoning_overrides or
      # a model swap stops following this pin.
      managedScope = pkgs.writeTextDir "config.yaml" ''
        agent:
          reasoning_overrides:
            grok-4.3: low
            grok-4.5: high
            grok-4.6: low
            grok-4.7: medium
      '';
      limp = "${config.home.homeDirectory}/Dropbox/AgentGarden/Scripts/limpMode.sh";
      mkLimpWrapper =
        action:
        pkgs.writeShellApplication {
          name = "limpmode-${action}";
          runtimeInputs = [
            pkgs.bash
            pkgs.coreutils
            pkgs.git
            pkgs.gnugrep
            pkgs.python3
            pkgs.systemd
          ];
          text = ''
            export PATH="/run/wrappers/bin:/run/current-system/sw/bin:/etc/profiles/per-user/${config.home.username}/bin:${config.home.homeDirectory}/.nix-profile/bin:$PATH"
            export HOME="${config.home.homeDirectory}"
            export HERMES_HOME="${hermesHome}"
            exec ${pkgs.bash}/bin/bash ${lib.escapeShellArg limp} ${action}
          '';
        };
      mkLimpService = action: {
        Unit.Description = "Agent Garden limp mode ${action}";
        Service = {
          Type = "oneshot";
          ExecStart = "${mkLimpWrapper action}/bin/limpmode-${action}";
          TimeoutStartSec = "10min";
        };
      };
    in
    {
      imports = [
        inputs.hermes-agent.homeManagerModules.default
        self.homeModules.denix
        self.homeModules.agents
        (self.lib.mkHermesDashboard {
          binName = "hermes-dashboard-desktop";
          appName = "hermes";
          desktopName = "Hermes";
          comment = "Hermes dashboard in qutebrowser";
          unit = "hermes-dashboard.service";
          port = dashPort;
        })
      ];

      home.sessionVariables.HERMES_HOME = hermesHome;
      home.sessionVariables.HERMES_MANAGED_DIR = "${managedScope}";

      programs.hermes-agent = {
        enable = true;
        package = hermesPkg;
        desktop.enable = false;
      };

      services.hermes-agent = {
        enable = true;
        package = hermesPkg;
        hermesHome = hermesHome;
        gateway.enable = true;
        backend.mode = "none";
        # Unit PATH is hermes + bash + coreutils + git + extraPackages.
        # Login PATH is not inherited. Cron scope isolation does
        # shutil.which("systemd-run"). Missing bin fails the probe and the
        # warning text blames the user bus. Dispatch stays degraded, so
        # KillMode=control-group kills the job when the gateway restarts.
        extraPackages = [ pkgs.systemd ];
        hermesHomeFiles = {
          "skills/denix-host/SKILL.md" = ./denix-host/SKILL.md;
          "skins/catppuccin-mocha.yaml" = ./hermes-catppuccin/catppuccin-mocha.skin.yaml;
          "dashboard-themes/catppuccin-mocha.yaml" = ./hermes-catppuccin/catppuccin-mocha.dashboard.yaml;
        };
        settings = {
          model.provider = "xai-oauth";
          # Root ~/Hermes/config.yaml only. Profile files pin their own model.
          # Was grok-4.6, and activation kept writing that over the root file.
          model.default = "grok-4.7";
          # Catppuccin Mocha for CLI/TUI skin + Web dashboard theme.
          display.skin = "catppuccin-mocha";
          dashboard.theme = "catppuccin-mocha";
          # Banner is noise while denix-rebuild tracks upstream HEAD.
          updates.check = false;
          # Root ~/Hermes/config.yaml only. The HM module deep-merges settings
          # and keeps every other key. Hand-set multiplex dies if this is absent
          # and an activation rewrites the gateway section.
          gateway.multiplex_profiles = true;
          # Local plugin at ~/Hermes/plugins/hermes-session-reset-policy (do not
          # hermes plugins update — that overwrites the thread-skip patch).
          plugins.enabled = [ "hermes-session-reset-policy" ];
          terminal.backend = "local";
          terminal.cwd = ".";
          terminal.timeout = 600;
          approvals.mode = "smart";
          approvals.smart_policy = ''
            Allow /run/wrappers/bin/sudo -n /run/current-system/sw/bin/nixos-rebuild test --flake ${config.denix.flakePath}#* so the agent can loop a failing eval. Never pass --sudo.
            Allow nixos-rebuild boot after a successful test when the Denix module goal is achieved. There is no set-changes phrase.
            Allow nixos-rebuild switch only on the Sunday timer, or when the user said update this turn. Not nix flake update.
            Allow git push when the user said push this turn, or local time is 19:00-07:00 SAST and the push is work finished this session. Never --force.
            Deny git push --force, git reset --hard, and any write outside ${config.denix.flakePath}.
          '';
        };
        environment = {
          API_SERVER_ENABLED = "true";
          API_SERVER_HOST = "127.0.0.1";
          API_SERVER_PORT = toString apiPort;
          # hermes_cli.managed_scope.get_managed_dir(): read every call, no
          # caching at import, so one env var covers every multiplexed profile
          # this gateway process serves.
          HERMES_MANAGED_DIR = "${managedScope}";
        };
        environmentFiles = [ secretsEnv ];
      };

      systemd.user.services.hermes-proxy = {
        Unit = {
          Description = "Hermes xAI subscription proxy";
          After = [ "hermes-agent.service" ];
        };
        Service = {
          ExecStart = "${hermesPkg}/bin/hermes proxy start --provider xai --host 127.0.0.1 --port ${toString proxyPort}";
          Restart = "on-failure";
          RestartSec = "5s";
          Environment = [ "HERMES_HOME=${hermesHome}" ];
          WorkingDirectory = hermesHome;
        };
        Install.WantedBy = [ "default.target" ];
      };

      systemd.user.services.hermes-dashboard = {
        Unit = {
          Description = "Hermes Web Dashboard";
          After = [ "hermes-agent.service" ];
        };
        Service = {
          ExecStart = "${hermesPkg}/bin/hermes dashboard --no-open --host 127.0.0.1 --port ${toString dashPort}";
          Restart = "on-failure";
          RestartSec = "5s";
          Environment = [ "HERMES_HOME=${hermesHome}" ];
          WorkingDirectory = hermesHome;
        };
        Install.WantedBy = [ "default.target" ];
      };

      systemd.user.services.limpmode-on = mkLimpService "on";
      systemd.user.services.limpmode-off = mkLimpService "off";
      systemd.user.timers.limpmode-on = {
        Unit.Description = "Limp mode on at 19:00 SAST";
        Timer = {
          OnCalendar = "*-*-* 19:00:00 Africa/Johannesburg";
          Persistent = false;
          Unit = "limpmode-on.service";
        };
        Install.WantedBy = [ "timers.target" ];
      };
      systemd.user.timers.limpmode-off = {
        Unit.Description = "Limp mode off at 07:00 SAST";
        Timer = {
          OnCalendar = "*-*-* 07:00:00 Africa/Johannesburg";
          Persistent = false;
          Unit = "limpmode-off.service";
        };
        Install.WantedBy = [ "timers.target" ];
      };

      home.activation.hermesDirs = config.lib.dag.entryAfter [ "writeBoundary" ] ''
        mkdir -p ${lib.escapeShellArg hermesHome}
        if [ ! -f ${lib.escapeShellArg secretsEnv} ]; then
          umask 077
          printf '%s\n' '# API_SERVER_KEY=replace-me' > ${lib.escapeShellArg secretsEnv}
        fi
        # Seed Catppuccin into every profile home. CLI skins and dashboard themes
        # resolve from the active profile's HERMES_HOME, not only the root tree.
        skinSrc=${lib.escapeShellArg hermesHome}/skins/catppuccin-mocha.yaml
        dashSrc=${lib.escapeShellArg hermesHome}/dashboard-themes/catppuccin-mocha.yaml
        if [ -d ${lib.escapeShellArg hermesHome}/profiles ]; then
          for profile in ${lib.escapeShellArg hermesHome}/profiles/*; do
            [ -d "$profile" ] || continue
            mkdir -p "$profile/skins" "$profile/dashboard-themes"
            if [ -f "$skinSrc" ]; then
              cp -f "$skinSrc" "$profile/skins/catppuccin-mocha.yaml"
            fi
            if [ -f "$dashSrc" ]; then
              cp -f "$dashSrc" "$profile/dashboard-themes/catppuccin-mocha.yaml"
            fi
          done
        fi
      '';
    };
}
