{ self, inputs, ... }: {
  # Agent packages: Grok Bot, Claude Code, Antigravity CLI, and Herdr.
  # Base module. Imported by homeModules.agentgarden and homeModules.cursor, or
  # alone. Deduplicated via top-level `key`, so a host may import cursor and
  # agentgarden together. Do not add it to home-manager.sharedModules.
  #
  # Grok Bot comes from the flake input grok-bot (github:jordangarrison/grok-bot-flake).
  # Claude Code is pkgs.claude-code from nixpkgs (unfree: native binary, fetched
  # as a compressed claude.zst — not an npm/nodejs bundle).
  # The nixpkgs build disables Claude Code's self-updater. It moves with flake.lock.
  # Antigravity CLI is pkgs.antigravity-cli. Main program is agy, not the IDE.
  # agy is wrapped with AGY_CLI_FORCE_FILE_TOKEN_STORAGE (file token, no keyring).
  # Herdr is pkgs.herdr (terminal agent multiplexer, binary herdr).
  # Cursor is homeModules.cursor, which imports this module (not the reverse).
  # Hermes comes from homeModules.hermes, imported here but inert: nothing is
  # installed until the host sets services.hermes-agent.enable = true.
  #
  # Per-girl launchers: code-<girl> runs claude, agy-<girl> runs agy, both from
  # ~/Dropbox/AgentGarden/<Dept>/<Girl>, so each tool picks up that girl's
  # CLAUDE.md / GEMINI.md. Extra args pass through. Add a new girl to
  # flake.lib.gardenGirls below (hermes = true when ~/Hermes/profiles/<girl> exists;
  # agentgarden then also makes hermes-<girl>).
  flake.lib.gardenGirls = {
    Eta = {
      dept = "Eng";
      hermes = true;
    };
    Kappa = {
      dept = "Eng";
      hermes = true;
    };
    Lambda = {
      dept = "Eng";
      hermes = true;
    };
    Gamma = {
      dept = "FnA";
      hermes = true;
    };
    Iota = {
      dept = "FnA";
      hermes = true;
    };
    Xi = {
      dept = "MnI";
      hermes = false;
    };
    Zeta = {
      dept = "MnI";
      hermes = false;
    };
    Alpha = {
      dept = "Ops";
      hermes = true;
    };
    Delta = {
      dept = "Ops";
      hermes = true;
    };
    Epsilon = {
      dept = "QAC";
      hermes = false;
    };
    Mu = {
      dept = "QAC";
      hermes = true;
    };
    Nu = {
      dept = "QAC";
      hermes = true;
    };
    Beta = {
      dept = "RnD";
      hermes = true;
    };
    Omicron = {
      dept = "RnD";
      hermes = true;
    };
    Sigma = {
      dept = "RnD";
      hermes = true;
    };
    Theta = {
      dept = "RnD";
      hermes = true;
    };
  };

  flake.homeModules.agents = {
    key = "denix-agents";
    imports = [
      self.homeModules.hermes
      (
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
          girls = self.lib.gardenGirls;
          # agy keeps its OAuth token in the Secret Service keyring (KWallet on
          # Plasma). Core's ly autologin types no password, so pam_kwallet
          # cannot open kdewallet at login and the lock screen does not open it
          # either. agy's keyring load then blocks on the unlock prompt, times
          # out after 5 s, and print mode never authenticates. Force agy's own
          # file token storage instead. Wrapped here so bare agy and every
          # agy-<girl> launcher get it.
          agy = pkgs.symlinkJoin {
            name = "antigravity-cli-${pkgs.antigravity-cli.version}";
            paths = [ pkgs.antigravity-cli ];
            nativeBuildInputs = [ pkgs.makeWrapper ];
            postBuild = ''
              rm -f $out/bin/agy
              makeWrapper ${pkgs.antigravity-cli}/bin/agy $out/bin/agy \
                --set AGY_CLI_FORCE_FILE_TOKEN_STORAGE true
            '';
            meta.mainProgram = "agy";
          };
          mkLauncher =
            prefix: bin: girl: dept:
            pkgs.writeShellScriptBin "${prefix}-${lib.toLower girl}" ''
              dir=${lib.escapeShellArg "${garden}/Members/${girl}"}
              cd "$dir" || { echo "${prefix}-${lib.toLower girl}: $dir missing" >&2; exit 1; }
              exec ${bin} "$@"
            '';
          launchers = lib.concatLists (
            lib.mapAttrsToList (girl: g: [
              (mkLauncher "code" (lib.getExe pkgs.claude-code) girl g.dept)
              (mkLauncher "agy" "${agy}/bin/agy" girl g.dept)
            ]) girls
          );
        in
        {
          home.packages = [
            grokBotPkg
            pkgs.claude-code
            agy
            pkgs.herdr
          ]
          ++ launchers;
        }
      )
    ];
  };
}
