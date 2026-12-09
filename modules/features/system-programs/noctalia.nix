{ self, inputs, ... }: {
  perSystem = { pkgs, ... }: {
    packages.myNoctalia =
      let
        # nixpkgs renamed noctalia-shell -> noctalia (v5) somewhere after
        # this pin: v5 is a from-scratch native C++ rewrite (old was a
        # QML/Quickshell shell) that reads TOML against a brand new
        # schema, with no importer for the old JSON config. noctalia.json
        # here targets the old shell's settingsVersion 59 format, so pin
        # the v4 recipes (noctalia-qs + noctalia-shell) from the last
        # nixpkgs rev before the removal. Only the recipes come from the
        # old tree; they are built with the current pkgs. A whole old
        # nixpkgs links quickshell to an older glibc than the system
        # mesa in /run/opengl-driver, EGL fails to load, and the shell
        # runs with no layer surfaces (no bar).
        oldSrc = builtins.fetchTarball {
          url = "https://github.com/NixOS/nixpkgs/archive/6774f7bc253789b113a4f39285dc0fa100abeacc.tar.gz";
          sha256 = "sha256-MYiI+CzL0tuWgRPjGsKCDHqYs2T3OzMlMQWOYWG0qso=";
        };
        # Qt 6.12 moc needs complete types for QObject* Q_PROPERTYs; the
        # hyprland/i3 ipc headers only forward-declare monitor/workspace.
        # Append both includes (all #pragma once). i3 connection.hpp is
        # included by controller.hpp before the controller exists, so
        # i3 patches only the headers below it. Same for pipewire's
        # PwNodeIface (defined in qml.hpp).
        noctalia-qs = (pkgs.callPackage "${oldSrc}/pkgs/by-name/no/noctalia-qs/package.nix" { }).overrideAttrs (old: {
          postPatch = (old.postPatch or "") + ''
            for h in src/wayland/hyprland/ipc/*.hpp \
                     src/x11/i3/ipc/{controller,monitor,workspace,qml}.hpp; do
              printf '\n#include "monitor.hpp"\n#include "workspace.hpp"\n' >> "$h"
            done
            for h in src/services/pipewire/{peak,spectrum}.hpp; do
              printf '\n#include "qml.hpp"\n' >> "$h"
            done
          '';
        });
        # Qt 6.12 QtQuick exports its own `Color` singleton, which
        # shadows Commons/Color.qml: every Color.m* is undefined (black
        # and white, transparent bar). Rename the shell's singleton.
        noctalia-shell = (pkgs.callPackage "${oldSrc}/pkgs/by-name/no/noctalia-shell/package.nix" {
          inherit noctalia-qs;
        }).overrideAttrs (old: {
          postPatch = (old.postPatch or "") + ''
            mv Commons/Color.qml Commons/NColor.qml
            find . -name '*.qml' -o -name '*.js' | xargs sed -i -E \
              -e 's/(^|[^A-Za-z0-9_."])Color\./\1NColor./g' \
              -e 's/target: Color$/target: NColor/'
          '';
        });
      in
      inputs.wrapper-modules.wrappers.noctalia-shell.wrap {
        inherit pkgs;
        package = noctalia-shell;
        settings =
          (builtins.fromJSON
            (builtins.readFile ./noctalia.json)).settings;
      };
  };
}
