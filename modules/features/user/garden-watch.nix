{ ... }:
{
  # Unison-only Garden user units that live outside Hermes.
  # Imported by homeModules.unisonHome only. Never import it from another host or
  # from agentgarden: both units must keep running when Hermes is down.
  # Neither unit is ordered after, bound to, or part of hermes-agent.service.
  #
  # code-epsilon: headless Claude Code Remote Control server for Epsilon.
  #   stdout is discarded because it redraws its status screen constantly.
  # garden-service-watch: oneshot run of
  #   ~/Dropbox/AgentGarden/Scripts/check-and-restart-services.sh every 15 min,
  #   07:00-20:45 local. A frozen-Hermes restart waits for the Discord bots, so
  #   the start timeout is long.
  flake.homeModules.gardenWatch =
    { pkgs, config, ... }:
    let
      home = config.home.homeDirectory;
      user = config.home.username;
      env = [
        "HOME=${home}"
        "PATH=${pkgs.claude-code}/bin:/etc/profiles/per-user/${user}/bin:/run/current-system/sw/bin:${home}/.nix-profile/bin"
      ];
    in
    {
      systemd.user.services.code-epsilon = {
        Unit = {
          Description = "Claude Code Remote Control server for Epsilon (code-epsilon)";
          StartLimitIntervalSec = 0;
        };
        Service = {
          Type = "simple";
          WorkingDirectory = "${home}/Dropbox/AgentGarden/QAC/Epsilon";
          ExecStart = "${pkgs.claude-code}/bin/claude remote-control --name code-epsilon --permission-mode auto";
          Environment = env;
          Restart = "always";
          RestartSec = 30;
          StandardOutput = "null";
          StandardError = "journal";
        };
        Install.WantedBy = [ "default.target" ];
      };

      systemd.user.services.garden-service-watch = {
        Unit.Description = "Outside-Hermes health check for Dropbox, Grok Bot and Hermes";
        Service = {
          Type = "oneshot";
          ExecStart = "${home}/Dropbox/AgentGarden/Scripts/check-and-restart-services.sh";
          Environment = env;
          TimeoutStartSec = "15min";
        };
      };

      systemd.user.timers.garden-service-watch = {
        Unit.Description = "Run garden-service-watch every 15 min, 07:00-20:45";
        Timer = {
          OnCalendar = "*-*-* 07..20:00/15";
          Persistent = false;
        };
        Install.WantedBy = [ "timers.target" ];
      };
    };
}
