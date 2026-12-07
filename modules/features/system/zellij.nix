{ self, inputs, ... }: {
  flake.nixosModules.zellij = { pkgs, lib, ... }: {
    environment.systemPackages = with pkgs; [
      zellij
    ];

    environment.etc."zellij/config.kdl".text = ''
      theme "catppuccin-mocha"
    '';

    environment.sessionVariables.ZELLIJ_CONFIG_DIR = "/etc/zellij";
  };
}
