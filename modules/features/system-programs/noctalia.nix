{ self, inputs, ... }: {
  perSystem = { pkgs, ... }: {
    packages.myNoctalia =
      let
        # nixpkgs renamed noctalia-shell -> noctalia (v5) somewhere after
        # this pin: v5 is a from-scratch native C++ rewrite (old was a
        # QML/Quickshell shell) that reads TOML against a brand new
        # schema, with no importer for the old JSON config. noctalia.json
        # here targets the old shell's settingsVersion 59 format, so pin
        # noctalia-shell itself to the last nixpkgs rev before the
        # rewrite rather than following the flake's main nixpkgs input
        # (bumped for a newer Cursor).
        oldNixpkgs = import (builtins.fetchTarball {
          url = "https://github.com/NixOS/nixpkgs/archive/6774f7bc253789b113a4f39285dc0fa100abeacc.tar.gz";
          sha256 = "sha256-MYiI+CzL0tuWgRPjGsKCDHqYs2T3OzMlMQWOYWG0qso=";
        }) { system = pkgs.stdenv.hostPlatform.system; };
      in
      inputs.wrapper-modules.wrappers.noctalia-shell.wrap {
        inherit pkgs;
        package = oldNixpkgs.noctalia-shell;
        settings =
          (builtins.fromJSON
            (builtins.readFile ./noctalia.json)).settings;
      };
  };
}
