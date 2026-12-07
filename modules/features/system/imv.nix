{ self, inputs, ... }: {
  flake.nixosModules.imv = { pkgs, lib, ... }: {
    environment.systemPackages = with pkgs; [
      imv
    ];

    environment.etc.imv_config.text = ''
      [options]
      background = 1e1e2e
    '';

    xdg.mime.defaultApplications = {
      "image/jpeg" = "imv.desktop";
      "image/png" = "imv.desktop";
      "image/gif" = "imv.desktop";
      "image/webp" = "imv.desktop";
      "image/svg+xml" = "imv.desktop";
      "image/bmp" = "imv.desktop";
      "image/tiff" = "imv.desktop";
      "image/avif" = "imv.desktop";
      "image/heic" = "imv.desktop";
      "image/*" = "imv.desktop";
    };
  };
}
