{ self, inputs, ... }: {
  # Agent packages: Grok Bot, Claude Code, Antigravity CLI, and Herdr.
  # homeModules.hermes imports this. aureliusHome imports it directly
  # (Aurelius does not import hermes). Do not also import it from a host
  # that already imports hermes, and do not add it to home-manager.sharedModules.
  #
  # Grok Bot comes from the flake input grok-bot (github:jordangarrison/grok-bot-flake).
  # Claude Code is pkgs.claude-code from nixpkgs (unfree: native binary, fetched
  # as a compressed claude.zst — not an npm/nodejs bundle).
  # The nixpkgs build disables Claude Code's self-updater. It moves with flake.lock.
  # Antigravity CLI is pkgs.antigravity-cli. Main program is agy, not the IDE.
  # Herdr is pkgs.herdr (terminal agent multiplexer, binary herdr).
  # cursor is homeModules.cursor. This module imports it.
  flake.homeModules.agents =
    { pkgs, inputs, ... }:
    let
      system = pkgs.stdenv.hostPlatform.system;
      grokBotPkg = inputs.grok-bot.packages.${system}.default;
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
      ];
    };
}
