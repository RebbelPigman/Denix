{ ... }:
{
  # Shared Home Manager options for Denix paths.
  # Deduplicated via top-level `key` so myHomeManager (NixOS) and standalone
  # homeModules (catfish, agentgarden) can all import it safely.
  flake.homeModules.denix = {
    key = "denix-home-options";
    imports = [
      (
        { config, lib, ... }:
        {
          options.denix = {
            flakePath = lib.mkOption {
              type = lib.types.str;
              default = "${config.home.homeDirectory}/Dropbox/AgentGarden/Projects/Denix";
              defaultText = lib.literalExpression ''
                "''${config.home.homeDirectory}/Dropbox/AgentGarden/Projects/Denix"
              '';
              description = "Absolute path to the local Denix flake checkout.";
            };
          };
        }
      )
    ];
  };
}
