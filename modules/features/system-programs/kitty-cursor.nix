{ self, ... }:
{
  # Kitty: black cat XCursor theme by Noiire (commissioned by Ziron), Linux port
  # from the KDE Store, mirrored at github:RebbelPigman/KittyCursor.
  # Fetched by rev + hash (no flake input, so flake.lock stays untouched).
  # Bump: new rev, then `nix-prefetch-url --unpack <archive url>` → `nix hash convert`.
  perSystem =
    { pkgs, ... }:
    {
      packages.kittyCursor = pkgs.stdenvNoCC.mkDerivation {
        pname = "kitty-cursor";
        version = "0-unstable-2026-12-20";
        src = pkgs.fetchFromGitHub {
          owner = "RebbelPigman";
          repo = "KittyCursor";
          rev = "2582b9079a27057f9bcc0e348fcdd5c3a87f96ef";
          hash = "sha256-yfw8g2tlDaCXLTZ4ziGiAxL4Gpy559hgktk2efyw2o0=";
        };
        dontBuild = true;
        installPhase = ''
          mkdir -p $out/share/icons
          cp -r Kitty $out/share/icons/Kitty
        '';
      };
    };

  # Imported by core, so sway, niri and plasma all see
  # /run/current-system/sw/share/icons/Kitty. Each compositor picks it by name
  # (sway session env, niri cursor block, plasma-manager workspace.cursor).
  flake.nixosModules.kittyCursor =
    { pkgs, lib, ... }:
    {
      environment.systemPackages = [ self.packages.${pkgs.stdenv.hostPlatform.system}.kittyCursor ];
      environment.variables.XCURSOR_THEME = lib.mkDefault "Kitty";
    };
}
