{ self, inputs, ... }: {
  flake.nixosModules.game = { pkgs, lib, ... }: {
    environment.systemPackages = with pkgs; [
      prismlauncher
      (heroic.override {
        extraPkgs =
          pkgs': with pkgs'; [
            gamescope
            gamemode
          ];
      })
    ];
    programs = {
      gamescope.enable = true;
      gamemode.enable = true;
      steam = {
        enable = true;
        remotePlay.openFirewall = true;
        # Dedicated-server ports stay closed. These hosts are laptops, not servers.
        dedicatedServer.openFirewall = false;
        localNetworkGameTransfers.openFirewall = true;
        extraCompatPackages = with pkgs; [
          proton-ge-bin
        ];
      };
    };
    # 32-bit ALSA for Steam / Proton. Hosts enable pipewire; this flag lives here.
    services.pipewire.alsa.support32Bit = true;
  };
}
