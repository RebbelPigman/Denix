{ inputs, ... }:
{
  # Generic Hermes Agent base. The only place that imports the upstream Home
  # Manager module. Deduplicated via top-level `key`. Imported by
  # homeModules.agents, so every agents / cursor / agentgarden host has the
  # options, but nothing is installed until the upstream switch is on:
  #   services.hermes-agent.enable = true;
  #
  # Non-Garden host: import hermes (or agents), flip that switch, and pick a
  # model through denix.hermes.{provider,model}. Grok is
  #   denix.hermes = { provider = "xai-oauth"; model = "grok-4.7"; };
  # Garden-only pieces (proxy, dashboard, theme, approvals, managed scope) live in
  # homeModules.agentgarden.
  #
  # The host NixOS module still needs users.users.<name>.linger = true. Home
  # Manager cannot enable linger. Without it the gateway dies at logout.
  flake.homeModules.hermes = {
    key = "denix-hermes";
    imports = [
      inputs.hermes-agent.homeManagerModules.default
      (
        {
          pkgs,
          config,
          lib,
          ...
        }:
        let
          cfg = config.denix.hermes;
          hermesPkg = inputs.hermes-agent.packages.${pkgs.stdenv.hostPlatform.system}.default;
          baseSettings = {
            # Root config.yaml only. Profile files pin their own model.
            model = {
              provider = cfg.provider;
              default = cfg.model;
              # Always emitted, even when null. Upstream deep-merges settings
              # into the on-disk config.yaml and keeps omitted keys, so leaving
              # this out would keep a previous provider's URL.
              base_url = cfg.baseUrl;
            };
            fallback_providers = cfg.fallbackProviders;
            # The upstream HM module always writes terminal.cwd =
            # workingDirectory (default: $HOME). An absolute cwd wins over the
            # directory you launched `hermes` from. "." is the documented
            # placeholder for "use launch dir" on the local CLI/TUI. systemd
            # WorkingDirectory stays $HOME so the gateway unit still has an
            # absolute path.
            terminal.cwd = ".";
          };
        in
        {
          options.denix.hermes = {
            home = lib.mkOption {
              type = lib.types.str;
              default = "${config.home.homeDirectory}/Hermes";
              defaultText = lib.literalExpression ''"''${config.home.homeDirectory}/Hermes"'';
              description = "HERMES_HOME: Hermes state, config, and profiles.";
            };
            provider = lib.mkOption {
              type = lib.types.str;
              default = "opencode-go";
              example = "xai-oauth";
              description = "Main model provider in the root config.yaml.";
            };
            model = lib.mkOption {
              type = lib.types.str;
              default = "deepseek-v4.1-flash";
              example = "grok-4.7";
              description = "Main model in the root config.yaml.";
            };
            baseUrl = lib.mkOption {
              type = lib.types.nullOr lib.types.str;
              default = null;
              description = ''
                Provider base URL override. null is written out explicitly so it
                clears a stale model.base_url already in config.yaml.
              '';
            };
            fallbackProviders = lib.mkOption {
              type = lib.types.listOf (lib.types.attrsOf lib.types.anything);
              default = [
                {
                  provider = "openrouter";
                  model = "deepseek/deepseek-v4.1-flash-1214";
                }
                {
                  provider = "openrouter";
                  model = "deepseek/deepseek-v4.1-flash-1017";
                }
                {
                  provider = "openrouter";
                  model = "nvidia/nemotron-3.5-super-vl:free";
                }
              ];
              description = ''
                Ordered fallback_providers entries. The openrouter defaults need
                OPENROUTER_API_KEY in the gateway environment.
              '';
            };
            extraSettings = lib.mkOption {
              type = lib.types.attrsOf lib.types.anything;
              default = { };
              description = ''
                Extra config.yaml settings, deep-merged over the base settings
                (lists replace). Set this instead of
                services.hermes-agent.settings.
              '';
            };
          };

          config = lib.mkIf config.services.hermes-agent.enable {
            programs.hermes-agent = {
              enable = lib.mkDefault true;
              desktop.enable = lib.mkDefault false;
            };

            services.hermes-agent = {
              # The only package pin. programs.hermes-agent.package stays unset so
              # upstream's CLI package follows this one, also when a host overrides it.
              package = lib.mkDefault hermesPkg;
              hermesHome = cfg.home;
              gateway.enable = lib.mkDefault true;
              backend.mode = lib.mkDefault "none";
              # Unit PATH is hermes + bash + coreutils + git + extraPackages.
              # Login PATH is not inherited, so agent CLI tools are listed here.
              # systemd is required: cron scope isolation does
              # shutil.which("systemd-run"). Missing bin fails the probe and the
              # warning text blames the user bus. Dispatch stays degraded, so
              # KillMode=control-group kills the job when the gateway restarts.
              extraPackages = [
                pkgs.systemd
                pkgs.gnugrep
                pkgs.findutils
                pkgs.gnused
                pkgs.gawk
                pkgs.gnutar
                pkgs.gzip
                pkgs.unzip
                pkgs.zip
                pkgs.curl
                pkgs.wget
                pkgs.jq
                pkgs.fzf
                pkgs.less
                pkgs.diffutils
                pkgs.file
                pkgs.procps
                pkgs.tree
                pkgs.which
                pkgs.man-db
                pkgs.rsync
                pkgs.sqlite
                pkgs.fd
                pkgs.bat
                pkgs.tmux
                pkgs.screen
                pkgs.bc
                pkgs.openssl
                pkgs.gnupg
                pkgs.bind.dnsutils
                pkgs.iputils
                pkgs.iproute2
                pkgs.lsof
                pkgs.strace
              ];
              # Single definition, plain values only. The upstream settings type
              # serializes lib.mkDefault as a literal `_type: override`.
              settings = lib.recursiveUpdate baseSettings cfg.extraSettings;
            };
          };
        }
      )
    ];
  };
}
