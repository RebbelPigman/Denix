{ self, inputs, ... }: {
  # Agent packages: Grok Bot, Claude Code, Antigravity CLI, and Herdr.
  # homeModules.agentgarden imports this. aureliusHome imports it directly
  # (Aurelius does not import agentgarden). Do not also import it from a host
  # that already imports agentgarden, and do not add it to home-manager.sharedModules.
  #
  # Grok Bot comes from the flake input grok-bot (github:jordangarrison/grok-bot-flake).
  # Claude Code is pkgs.claude-code from nixpkgs (unfree: native binary, fetched
  # as a compressed claude.zst — not an npm/nodejs bundle).
  # The nixpkgs build disables Claude Code's self-updater. It moves with flake.lock.
  # Antigravity CLI is pkgs.antigravity-cli. Main program is agy, not the IDE.
  # Herdr is pkgs.herdr (terminal agent multiplexer, binary herdr).
  # cursor is homeModules.cursor. This module imports it.
  #
  # Per-girl launchers: code-<girl> runs claude, agy-<girl> runs agy, both from
  # ~/Dropbox/AgentGarden/<Dept>/<Girl>, so each tool picks up that girl's
  # CLAUDE.md / GEMINI.md. Extra args pass through. Add a new girl to `girls`.
  flake.homeModules.agents =
    {
      pkgs,
      lib,
      config,
      inputs,
      ...
    }:
    let
      system = pkgs.stdenv.hostPlatform.system;
      grokBotPkg = inputs.grok-bot.packages.${system}.default;
      garden = "${config.home.homeDirectory}/Dropbox/AgentGarden";
      girls = {
        Eta = "Eng";
        Kappa = "Eng";
        Lambda = "Eng";
        Gamma = "FnA";
        Iota = "FnA";
        Xi = "MnI";
        Zeta = "MnI";
        Alpha = "Ops";
        Delta = "Ops";
        Epsilon = "QAC";
        Mu = "QAC";
        Nu = "QAC";
        Beta = "RnD";
        Omicron = "RnD";
        Sigma = "RnD";
        Theta = "RnD";
      };
      mkLauncher =
        prefix: bin: girl: dept:
        pkgs.writeShellScriptBin "${prefix}-${lib.toLower girl}" ''
          dir=${lib.escapeShellArg "${garden}/${dept}/${girl}"}
          cd "$dir" || { echo "${prefix}-${lib.toLower girl}: $dir missing" >&2; exit 1; }
          exec ${bin} "$@"
        '';
      launchers = lib.concatLists (
        lib.mapAttrsToList (girl: dept: [
          (mkLauncher "code" (lib.getExe pkgs.claude-code) girl dept)
          (mkLauncher "agy" "${pkgs.antigravity-cli}/bin/agy" girl dept)
        ]) girls
      );
    in
    {
      imports = [
        self.homeModules.cursor
      ];
      home.packages = [
        grokBotPkg
        pkgs.claude-code
        pkgs.antigravity-cli
        pkgs.herdr
      ]
      ++ launchers;
    };
}
