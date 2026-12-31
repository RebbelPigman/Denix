{ self, inputs, ... }:
{
  # Communication software stack: Vesktop (renamed to Discord with Discord icon
  # and Catppuccin Mocha Mauve theme) + Proton Mail Desktop (Catppuccin Mocha
  # Mauve CSS compiled from catppuccin-mocha-userstyles and injected into its
  # Electron webContents).
  flake.nixosModules.coms =
    { pkgs, lib, ... }:
    let
      c = self.lib.theme.colors;

      # Official catppuccin/discord visual-refresh build (nixpkgs's
      # catppuccin-discord is pinned pre-visual-refresh from 2024-12-08).
      vesktopThemeName = "catppuccin-mocha-mauve.theme.css";
      vesktopTheme = pkgs.fetchurl {
        name = vesktopThemeName;
        url = "https://raw.githubusercontent.com/catppuccin/discord/0d8c7aaea33c655bb9e4c93d352a28f3baa69a75/dist/catppuccin-mocha-mauve.theme.css";
        hash = "sha256-kX6O2wxQpZvCF2RjsP4yH+Ojvijd8KJ/uCVu/VObTOg=";
      };

      discordIconSvg = "${pkgs.tela-circle-icon-theme}/share/icons/Tela-circle/scalable/apps/discord.svg";
      discordTrayPng =
        pkgs.runCommand "discord-tray-icon.png"
          {
            nativeBuildInputs = [ pkgs.librsvg ];
          }
          ''
            rsvg-convert -w 64 -h 64 ${discordIconSvg} -o $out
          '';

      vesktopLauncher = pkgs.writeShellScript "vesktop" ''
        set -eu
        cfg="''${XDG_CONFIG_HOME:-$HOME/.config}/vesktop"
        mkdir -p "$cfg/themes" "$cfg/settings" "$cfg/userAssets"
        ln -sfn "${vesktopTheme}" "$cfg/themes/${vesktopThemeName}"
        ln -sfn "${discordTrayPng}" "$cfg/userAssets/tray"

        vencord_cfg="$cfg/settings/settings.json"
        if [ ! -s "$vencord_cfg" ]; then
          printf '{"enabledThemes":["%s"]}\n' "${vesktopThemeName}" > "$vencord_cfg"
        elif ${lib.getExe pkgs.jq} -e '((.enabledThemes // []) | length) == 0' "$vencord_cfg" >/dev/null 2>&1; then
          tmp="$(mktemp "$cfg/settings/.settings.XXXXXX")"
          if ${lib.getExe pkgs.jq} --arg t "${vesktopThemeName}" '.enabledThemes = [$t]' "$vencord_cfg" > "$tmp"; then
            mv "$tmp" "$vencord_cfg"
          else
            rm -f "$tmp"
          fi
        fi

        vesktop_cfg="$cfg/settings.json"
        if [ ! -s "$vesktop_cfg" ]; then
          printf '{"splashTheming":true,"splashBackground":"%s","splashColor":"%s"}\n' "${c.base}" "${c.text}" > "$vesktop_cfg"
        elif ${lib.getExe pkgs.jq} -e '(.splashTheming == null) or (.splashBackground == null)' "$vesktop_cfg" >/dev/null 2>&1; then
          tmp="$(mktemp "$cfg/.settings.XXXXXX")"
          if ${lib.getExe pkgs.jq} --arg bg "${c.base}" --arg fg "${c.text}" \
            '.splashTheming //= true | .splashBackground //= $bg | .splashColor //= $fg' \
            "$vesktop_cfg" > "$tmp"; then
            mv "$tmp" "$vesktop_cfg"
          else
            rm -f "$tmp"
          fi
        fi

        exec ${pkgs.vesktop}/bin/vesktop "$@"
      '';

      # Wrap Vesktop so:
      # 1. vesktop.desktop displays Name=Discord and Icon=discord (keeping Exec
      #    and StartupWMClass=Vesktop so Niri/Sway/Plasma/Karousel rules match).
      # 2. hicolor ships discord.svg as a fallback for non-Tela icon themes.
      # 3. On launch, themes/catppuccin-mocha-mauve.theme.css and userAssets/tray
      #    are linked, and settings.json gets Mocha defaults without clobbering
      #    existing user settings.
      vesktopWrapped = pkgs.symlinkJoin {
        name = "vesktop-discord-${pkgs.vesktop.version}";
        paths = [ pkgs.vesktop ];
        postBuild = ''
          rm -f $out/share/applications/vesktop.desktop
          mkdir -p $out/share/applications $out/share/icons/hicolor/scalable/apps
          sed -E \
            -e 's/^Name(\[[^]]+\])?=Vesktop$/Name\1=Discord/' \
            -e 's/^Icon=vesktop$/Icon=discord/' \
            ${pkgs.vesktop}/share/applications/vesktop.desktop \
            > $out/share/applications/vesktop.desktop
          cp ${discordIconSvg} $out/share/icons/hicolor/scalable/apps/discord.svg

          rm -f $out/bin/vesktop
          ln -s ${vesktopLauncher} $out/bin/vesktop
        '';
      };

      # Compile Catppuccin Mocha Mauve CSS for Proton web apps from the pinned
      # userstyles flake inputs and strip the @-moz-document wrapper so Electron
      # accepts pure CSS.
      protonCatppuccinCss =
        pkgs.runCommand "proton-catppuccin-mocha.css"
          {
            nativeBuildInputs = [
              pkgs.lessc
              pkgs.python3
            ];
          }
          ''
            python3 - <<'PY'
            import os, re, subprocess
            from pathlib import Path

            src = Path("${inputs.catppuccin-mocha-userstyles}/individual/proton-catppuccin-mocha.user.css").read_text()
            lib_dir = Path("${inputs.catppuccin-userstyles}")

            body = re.sub(r"/\*\s*==UserStyle==.*?==/UserStyle==\s*\*/", "", src, count=1, flags=re.S)
            body = re.sub(
                r'@import\s+"https://userstyles\.catppuccin\.com/(lib/[^"]+)"\s*;',
                lambda m: f'@import "{lib_dir / m.group(1)}";',
                body,
            )
            preamble = "@lightFlavor: mocha;\n@darkFlavor: mocha;\n@accentColor: mauve;\n"
            proc = subprocess.run(["lessc", "-"], input=preamble + body, capture_output=True, text=True)
            if proc.returncode != 0:
                raise SystemExit(f"lessc failed: {proc.stderr}")

            css = proc.stdout
            m = re.search(r"@-moz-document[^{]+\{", css)
            if not m:
                raise SystemExit("expected @-moz-document block in compiled proton userstyle")
            inner = css[m.end():].rstrip()
            if not inner.endswith("}"):
                raise SystemExit("unbalanced @-moz-document block")
            inner = inner[:-1].strip()
            if "@-moz-document" in inner or not inner:
                raise SystemExit("invalid compiled proton CSS")
            Path(os.environ["out"]).write_text(inner + "\n")
            PY
          '';

      protonInjectJs = pkgs.writeText "proton-catppuccin-inject.js" ''
        ;(() => {
          try {
            const { app } = require("electron");
            const fs = require("fs");
            const css = fs.readFileSync("${protonCatppuccinCss}", "utf8");
            const hostRe = /^https:\/\/(account|mail|drive|calendar|lumo|pass|vpn|docs|photos|wallet|meet)\.proton\.me(\/|$)/;
            const keys = new WeakMap();
            const inject = async (wc) => {
              try {
                if (!wc || wc.isDestroyed()) return;
                if (!hostRe.test(wc.getURL())) return;
                const prev = keys.get(wc);
                const next = await wc.insertCSS(css);
                keys.set(wc, next);
                if (prev && !wc.isDestroyed()) {
                  wc.removeInsertedCSS(prev).catch(() => {});
                }
              } catch (_) {}
            };
            app.on("web-contents-created", (_event, wc) => {
              wc.on("dom-ready", () => { inject(wc); });
              wc.on("did-finish-load", () => { inject(wc); });
              wc.on("did-navigate-in-page", () => { inject(wc); });
            });
          } catch (e) {
            console.error("[denix-catppuccin]", e);
          }
        })();
      '';

      protonMailThemed = pkgs.protonmail-desktop.overrideAttrs (old: {
        preInstall = (old.preInstall or "") + ''
          asar extract usr/lib/proton-mail/resources/app.asar tmp-catppuccin
          rm usr/lib/proton-mail/resources/app.asar
          printf '\n' >> tmp-catppuccin/.webpack/main/index.js
          cat ${protonInjectJs} >> tmp-catppuccin/.webpack/main/index.js
          asar pack tmp-catppuccin/ usr/lib/proton-mail/resources/app.asar
          rm -fr tmp-catppuccin
        '';
      });
    in
    {
      # nheko links libolm 3.2.16, which nixpkgs flags as insecure (libolm is
      # deprecated upstream and unmaintained).
      nixpkgs.config.permittedInsecurePackages = [ "olm-3.2.16" ];

      environment.systemPackages = [
        vesktopWrapped
        protonMailThemed
        pkgs.nheko
        pkgs.proton-vpn
      ];

      systemd.user.tmpfiles.rules = [
        "L+ %h/.config/vesktop/themes/${vesktopThemeName} - - - - ${vesktopTheme}"
        "L+ %h/.config/vesktop/userAssets/tray - - - - ${discordTrayPng}"
      ];
    };
}
