{ self, ... }: {
  # Agent Garden: customization layer that turns on homeModules.hermes (generic
  # Hermes base: package, gateway, provider/model) and adds the Garden-only parts.
  # Imports homeModules.agents (Hermes base, Grok Bot, Claude Code, Antigravity CLI, Herdr; not Cursor)
  # and homeModules.gardendecider (local decider-routing scorer). Local models are not
  # part of this layer: the host imports homeModules.localAi beside it (unisonHome).
  # Provider and model follow the denix.hermes defaults in hermes.nix. Put root
  # config.yaml keys in denix.hermes.extraSettings, not services.hermes-agent.settings.
  # Import once from a host home module (unisonHome):
  #   imports = [ self.homeModules.catfish self.homeModules.agentgarden self.homeModules.cursor ];
  # Do not also import agents. This module already pulls it in. Import cursor beside it for the IDE.
  # Do not also add this to home-manager.sharedModules.
  # Limp-mode: both timers removed (limp mode off permanently). limpmode-on removed 2026-12-15, limpmode-off removed 2026-12-17 by Rebb's order.
  #
  # Host NixOS module still needs:
  #   users.users.rebb.linger = true;
  # Home Manager cannot enable linger. Without it these units die at logout.
  #
  # Secrets in ~/Hermes/secrets.env: the main provider's key, and
  # OPENROUTER_API_KEY for the fallback providers.
  # After the first switch, as rebb (hermes-proxy still serves xAI):
  #   hermes auth add xai-oauth
  # Dashboard:  http://127.0.0.1:9119  (hermes dashboard --no-open)
  # Agent API:  http://127.0.0.1:8642/v1  (needs API_SERVER_KEY in ~/Hermes/secrets.env)
  #
  # denix-rebuild overrides the hermes-agent input to github:NousResearch/hermes-agent
  # so each system rebuild evaluates upstream HEAD. flake.lock is the test/eval pin.
  #
  # Shared Home Manager helper for Hermes qute-app dashboard launchers
  # (used by both homeModules.agentgarden and homeModules.hermesRemoteWebui).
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

  flake.homeModules.agentgarden =
    {
      pkgs,
      config,
      lib,
      ...
    }:
    let
      hermesPkg = config.services.hermes-agent.package;
      hermesHome = config.denix.hermes.home;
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
      gardenDir = "${config.home.homeDirectory}/Dropbox/AgentGarden";
      # hermes-<girl>: Hermes CLI pinned to that girl's profile (-p, so the
      # sticky default profile does not matter), started in her Garden folder
      # (terminal.cwd = "." uses the launch dir). Girls with hermes = true in
      # flake.lib.gardenGirls (agents.nix). Extra args pass through, e.g.
      # `hermes-eta gateway status`.
      hermesLaunchers = lib.mapAttrsToList (
        girl: g:
        let
          bin = "hermes-${lib.toLower girl}";
          dir = "${gardenDir}/Members/${girl}";
        in
        pkgs.writeShellScriptBin bin ''
          cd ${lib.escapeShellArg dir} || { echo "${bin}: ${dir} missing" >&2; exit 1; }
          exec ${hermesPkg}/bin/hermes -p ${lib.toLower girl} "$@"
        ''
      ) (lib.filterAttrs (_: g: g.hermes) self.lib.gardenGirls);
    in
    {
      imports = [
        self.homeModules.denix
        self.homeModules.agents
        self.homeModules.gardendecider
        (self.lib.mkHermesDashboard {
          binName = "hermes-dashboard-desktop";
          appName = "hermes";
          desktopName = "Hermes";
          comment = "Hermes dashboard in qutebrowser";
          unit = "hermes-dashboard.service";
          port = dashPort;
        })
      ];

      home.packages = hermesLaunchers;

      # HERMES_HOME comes from the upstream module (services.hermes-agent.hermesHome).
      home.sessionVariables.HERMES_MANAGED_DIR = "${managedScope}";

      # Merged over the base settings in hermes.nix.
      denix.hermes.extraSettings = {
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

      services.hermes-agent = {
        enable = true;
        hermesHomeFiles = {
          "skins/catppuccin-mocha.yaml" = ./hermes-catppuccin/catppuccin-mocha.skin.yaml;
          "dashboard-themes/catppuccin-mocha.yaml" = ./hermes-catppuccin/catppuccin-mocha.dashboard.yaml;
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

      home.activation.hermesDirs = config.lib.dag.entryAfter [ "writeBoundary" ] ''
        mkdir -p ${lib.escapeShellArg hermesHome}
        if [ ! -f ${lib.escapeShellArg secretsEnv} ]; then
          umask 077
          printf '%s\n' '# API_SERVER_KEY=replace-me' > ${lib.escapeShellArg secretsEnv}
        fi
      '';

      # Seed Catppuccin into every profile home. CLI skins and dashboard themes
      # resolve from the active profile's HERMES_HOME, not only the root tree.
      # Copied from the Nix sources, not from the root tree, so the first run
      # already gets the current files.
      home.activation.hermesProfileThemes = lib.hm.dag.entryAfter [ "hermesAgentSetup" ] ''
        if [ -d ${lib.escapeShellArg hermesHome}/profiles ]; then
          for profile in ${lib.escapeShellArg hermesHome}/profiles/*; do
            [ -d "$profile" ] || continue
            mkdir -p "$profile/skins" "$profile/dashboard-themes"
            # install, not cp: store files are 0444 and the copy should stay writable.
            install -m 0644 ${./hermes-catppuccin/catppuccin-mocha.skin.yaml} \
              "$profile/skins/catppuccin-mocha.yaml"
            install -m 0644 ${./hermes-catppuccin/catppuccin-mocha.dashboard.yaml} \
              "$profile/dashboard-themes/catppuccin-mocha.yaml"
          done
        fi
      '';
    };
}
