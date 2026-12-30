{ self, inputs, ... }: {
  # NixOS: Plasma 6 + KDE extras + theme packages.
  # Home: workspace / fonts / desktops / shortcuts / window rules.
  # Karousel + geometry-change live in nixosModules.karousel / homeModules.karousel.
  flake.nixosModules.plasma = { config, pkgs, ... }: {
    imports = [
      self.nixosModules.desk
      self.nixosModules.karousel
    ];

    services.desktopManager.plasma6.enable = true;

    # Seed AccountsService avatar alongside core's ~/.face and ~/.face.icon so
    # Kickoff, KScreenLocker, and System Settings show the tracked avatar.
    systemd.tmpfiles.rules = [
      "L+ /var/lib/AccountsService/icons/${config.denix.user} - - - - ${self.lib.theme.assets.face}"
    ];

    # Session is Plasma (Wayland). startplasma-x11 is not offered:
    # core sets ly.x11Support = false and points xsessions at an empty dir.
    # programs.xwayland stays on. plasma6 sets it unconditionally.
    # That is XWayland, not the Xorg server. Steam and other X11 clients need it.

    programs.kdeconnect.enable = true;

    environment.systemPackages = with pkgs; [
      kdePackages.filelight
      kdePackages.partitionmanager
      kdePackages.ksystemlog
      kdePackages.kcharselect
      kdePackages.isoimagewriter
      kdePackages.neochat
      (catppuccin-kde.override {
        flavour = [ "mocha" ];
        accents = [ "mauve" ];
      })
    ];

    # Any HM user on a host that imports this module gets the rice.
    home-manager.sharedModules = [
      self.homeModules.plasma
      self.homeModules.karousel
    ];
  };

  flake.homeModules.plasma =
    {
      pkgs,
      lib,
      config,
      ...
    }:
    let
      f = self.lib.theme.fonts;
      kitty = lib.getExe pkgs.kitty;
      busctl = "${pkgs.systemd}/bin/busctl";
      kittyDrawr = pkgs.writeShellScript "kitty-drawr" ''
        ${busctl} --user call org.kde.KWin /KWin org.kde.KWin setCurrentDesktop i 3 >/dev/null 2>&1 || true
        exec ${kitty} --class kitty-drawr
      '';
      kwinRuleOrder = [
        "niri-floating-terms-calc"
        "niri-tiled-opacity"
        "niri-browser"
        "niri-desk"
        "niri-drawr-opacity"
        "niri-drawr-steam"
        "db7bd38e-f124-4fa7-8109-c20999584e48"
        "39f71359-d2dc-47bc-bd94-84b57fbf7a65"
        "086d49aa-4a6d-401c-b1a7-09799ee1306b"
      ];
    in
    {
      imports = [
        inputs.plasma-manager.homeModules.plasma-manager
      ];

      # Let Plasma own Qt. tela/qtct sets QT_QPA_PLATFORMTHEME=qt5ct and
      # widgetStyle=qt5ct-style, which ignore kdeglobals colors.
      qt = {
        enable = true;
        platformTheme.name = "kde";
      };

      # Chromium / GTK theming on Plasma:
      # Aurelius works because niri exports GTK_THEME=adw-gtk3-dark.
      # Plasma's kde-gtk-config wrote empty gtk-theme into settings.ini AND
      # dconf (/org/gnome/desktop/interface/gtk-theme=''). xdg-desktop-portal-gtk
      # serves that empty value and overrides settings.ini, so GTK/Chromium keep
      # Adwaita even after fixing settings.ini. Breeze matches gtk-2 gtkrc and
      # lets ~/.config/gtk-3.0/colors.css (Catppuccin) apply.
      home.sessionVariables.GTK_THEME = "Breeze";

      dconf.settings."org/gnome/desktop/interface".gtk-theme = "Breeze";

      # Core autologin: Plasma runs this as an xdg autostart unit, which then
      # waits for the other autostart/service jobs before asking
      # kscreenlocker (org.freedesktop.ScreenSaver) to lock.
      xdg.configFile."autostart/denix-lock-after-start.desktop".text = ''
        [Desktop Entry]
        Type=Application
        Name=Lock after session start
        Exec=${
          lib.getExe self.packages.${pkgs.stdenv.hostPlatform.system}.lockAfterStart
        } ${pkgs.dbus}/bin/dbus-send --session --print-reply --dest=org.freedesktop.ScreenSaver /ScreenSaver org.freedesktop.ScreenSaver.Lock
        OnlyShowIn=KDE;
        NoDisplay=true
        X-KDE-autostart-phase=2
      '';

      # Keep settings.ini / xsettingsd in sync when Plasma leaves theme blank.
      # Do not HM-manage the whole settings.ini — kde-gtk-config rewrites colors.
      home.activation.plasmaGtkThemeName = config.lib.dag.entryAfter [ "writeBoundary" ] ''
        for f in "$HOME/.config/gtk-3.0/settings.ini" "$HOME/.config/gtk-4.0/settings.ini"; do
          if [ -f "$f" ] && grep -q '^gtk-theme-name=$' "$f"; then
            run sed -i 's/^gtk-theme-name=$/gtk-theme-name=Breeze/' "$f"
          fi
        done
        xs="$HOME/.config/xsettingsd/xsettingsd.conf"
        if [ -f "$xs" ] && grep -q '^Net/ThemeName ""$' "$xs"; then
          run sed -i 's|^Net/ThemeName ""$|Net/ThemeName "Breeze"|' "$xs"
        fi
      '';

      programs.plasma = {
        enable = true;

        workspace = {
          # Store style already on the machine; package it if ~/.local/share
          # plasma/desktoptheme/Scratchy should survive a clean home.
          theme = "Scratchy";
          colorScheme = "CatppuccinMochaMauve";
          iconTheme = "Tela-circle-purple-dark";
          cursor = {
            theme = "Kitty";
            size = 48;
          };
          widgetStyle = "Breeze";
          windowDecorations = {
            library = "org.kde.breeze";
            theme = "Breeze";
          };
          wallpaperSlideShow = {
            path = "${config.home.homeDirectory}/Wallpapers";
            interval = 1800;
          };
          wallpaperFillMode = "preserveAspectCrop";
          wallpaperBackground.color = "30,30,46";
        };

        kscreenlocker.appearance.wallpaperSlideShow = {
          path = "${config.home.homeDirectory}/Wallpapers";
          interval = 1800;
        };

        fonts = {
          general = {
            family = f.sans;
            pointSize = 10;
          };
          fixedWidth = {
            family = f.mono;
            pointSize = 10;
          };
          small = {
            family = f.sans;
            pointSize = 8;
          };
          toolbar = {
            family = f.sans;
            pointSize = 10;
          };
          menu = {
            family = f.sans;
            pointSize = 10;
          };
          windowTitle = {
            family = f.sans;
            pointSize = 10;
          };
        };

        kwin = {
          virtualDesktops = {
            rows = 3;
            names = [
              "Browser"
              "Desk"
              "Drawr"
            ];
          };
          effects.hideCursor.enable = true;
        };

        kscreenlocker.timeout = 30;

        hotkeys.commands = {
          kitty-drawr = {
            name = "Kitty (Drawr)";
            key = "Meta+Shift+Return";
            command = "${kittyDrawr}";
            logs.enabled = false;
          };
          kitty-python = {
            name = "Kitty Python";
            key = "Meta+F1";
            command = "${kitty} python -q";
            logs.enabled = false;
          };
          kitty-yazi = {
            name = "Kitty Yazi";
            key = "Meta+F2";
            command = "${kitty} yazi";
            logs.enabled = false;
          };
          kitty-quarto = {
            name = "Kitty Quarto";
            key = "Meta+F11";
            command = "${kitty} --hold quarto";
            logs.enabled = false;
          };
          kitty-btop = {
            name = "Kitty btop";
            key = "Meta+F12";
            command = "${kitty} btop";
            logs.enabled = false;
          };
        };

        shortcuts = {
          ksmserver."Lock Session" = [
            "Screensaver"
            "Meta+Alt+L"
          ];
          ksmserver."Log Out" = "Ctrl+Alt+Del";
          "KDE Keyboard Layout Switcher" = {
            "Switch to Last-Used Keyboard Layout" = [ ];
            "Switch to Next Keyboard Layout" = "Meta+Alt+K";
          };
          kaccess."Toggle Screen Reader On and Off" = "Meta+Alt+S";
          kwin = {
            "Activate Window Demanding Attention" = "Meta+Ctrl+A";
            "Edit Tiles" = "Meta+T";
            Expose = "Ctrl+F9";
            ExposeAll = [
              "Launch (C)"
              "Ctrl+F10"
            ];
            ExposeClass = "Ctrl+F7";
            "Grid View" = "Meta+G";
            "Kill Window" = [
              "Meta+Shift+Q"
              "Meta+Ctrl+Esc"
            ];
            MoveMouseToCenter = [ ];
            MoveMouseToFocus = [ ];
            Overview = "Meta+O";
            "Show Desktop" = [ ];
            "Suspend Compositing" = "Alt+Shift+F12";
            "Switch One Desktop Down" = [ ];
            "Switch One Desktop Up" = [ ];
            "Switch One Desktop to the Left" = [ ];
            "Switch One Desktop to the Right" = [ ];
            "Switch Window Down" = "Meta+Alt+Down";
            "Switch Window Left" = "Meta+Alt+Left";
            "Switch Window Right" = "Meta+Alt+Right";
            "Switch Window Up" = "Meta+Alt+Up";
            "Switch to Desktop 1" = "Meta+1";
            "Switch to Desktop 2" = "Meta+2";
            "Switch to Desktop 3" = "Meta+3";
            "Switch to Desktop 4" = "Meta+4";
            "Switch to Desktop 5" = "Meta+5";
            "Switch to Desktop 6" = "Meta+6";
            "Switch to Desktop 7" = "Meta+7";
            "Switch to Desktop 8" = "Meta+8";
            "Switch to Desktop 9" = "Meta+9";
            "Switch to Desktop 10" = "Meta+0";
            "Switch to Next Desktop" = [
              "Meta+J"
              "Meta+Down"
            ];
            "Switch to Previous Desktop" = [
              "Meta+K"
              "Meta+Up"
            ];
            "Walk Through Windows" = [
              "Alt+Tab"
              "Meta+Tab"
            ];
            "Walk Through Windows (Reverse)" = [
              "Alt+Shift+Tab"
              "Meta+Shift+Tab"
            ];
            "Walk Through Windows of Current Application" = [
              "Alt+`"
              "Meta+`"
            ];
            "Walk Through Windows of Current Application (Reverse)" = [
              "Alt+~"
              "Meta+~"
            ];
            "Window Close" = [
              "Alt+F4"
              "Meta+Q"
            ];
            "Window Fullscreen" = "Meta+Shift+F";
            "Window Maximize" = [
              "Meta+F"
              "Meta+PgUp"
            ];
            "Window Minimize" = "Meta+PgDown";
            "Window One Desktop Down" = "Meta+Ctrl+Shift+Down";
            "Window One Desktop Up" = "Meta+Ctrl+Shift+Up";
            "Window One Desktop to the Left" = "Meta+Ctrl+Shift+Left";
            "Window One Desktop to the Right" = "Meta+Ctrl+Shift+Right";
            "Window Operations Menu" = "Alt+F3";
            "Window Quick Tile Bottom" = [ ];
            "Window Quick Tile Left" = [ ];
            "Window Quick Tile Right" = [ ];
            "Window Quick Tile Top" = [ ];
            "Window Restore" = "Meta+Backspace";
            "Window to Next Screen" = "Meta+Alt+Shift+Right";
            "Window to Previous Screen" = "Meta+Alt+Shift+Left";
            disableInputCapture = "Meta+Shift+Esc";
            view_actual_size = [ ];
            view_zoom_in = [ ];
            view_zoom_out = [ ];
          };
          org_kde_powerdevil.powerProfile = [
            "Battery"
            "Meta+B"
          ];
          plasmashell = {
            "activate application launcher" = [
              "Alt+F1"
              "Meta+Shift+D"
            ];
            "activate task manager entry 1" = [ ];
            "activate task manager entry 2" = [ ];
            "activate task manager entry 3" = [ ];
            "activate task manager entry 4" = [ ];
            "activate task manager entry 5" = [ ];
            "activate task manager entry 6" = [ ];
            "activate task manager entry 7" = [ ];
            "activate task manager entry 8" = [ ];
            "activate task manager entry 9" = [ ];
            clipboard_action = "Meta+Ctrl+X";
            cycle-panels = "Meta+Alt+P";
            "next activity" = "Meta+A";
            "previous activity" = "Meta+Shift+A";
            "show dashboard" = "Ctrl+F12";
            show-on-mouse-pos = [ ];
          };
          "services/kitty.desktop"._launch = "Meta+Return";
          "services/org.kde.krunner.desktop"._launch = "Meta+D";
          "services/qalculate-gtk.desktop"._launch = "Meta+F3";
          "services/grok-bot.desktop"._launch = "Meta+F4";
          "services/org.qutebrowser.qutebrowser.desktop"._launch = "Meta+F5";
          "services/brave-browser.desktop"._launch = "Meta+F6";
          "services/google-chrome.desktop"._launch = "Meta+F7";
          "services/md.obsidian.Obsidian.desktop"._launch = "Meta+F9";
          "services/cursor.desktop"._launch = "Meta+F10";
          "services/org.gnome.Nautilus.desktop"._launch = "Meta+E";
        };

        configFile = {
          kdeglobals.General = {
            AccentColor = "184,117,220";
            LastUsedCustomAccentColor = "184,117,220";
            XftAntialias = true;
            XftHintStyle = "hintslight";
            XftSubPixel = "none";
          };
          kdeglobals.KDE.contrast = 7;
          kdeglobals.KDE.frameContrast = 0.2;
          plasmarc.Theme.name = "Scratchy";
          kwinrc.Windows = {
            DelayFocusInterval = 150;
            FocusPolicy = "FocusFollowsMouse";
          };
          kwinrc.ElectricBorders.Top = "KRunner";
          kwinrc.Xwayland.Scale = 1;
          kwinrc."org.kde.kdecoration2".theme = "Breeze";
          # No grace: any lock (idle, Meta+Alt+L, login) needs the password at once.
          kscreenlockerrc.Daemon.LockGrace = 0;
          kscreenlockerrc.Greeter.WallpaperPlugin = "org.kde.slideshow";
          kscreenlockerrc."Greeter/Wallpaper/org.kde.slideshow/General" = {
            Color = "30,30,46";
            FillMode = 2;
            SlideshowMode = 0;
            SlidePaths = "${config.home.homeDirectory}/Wallpapers";
            SlideInterval = 1800;
          };
          kxkbrc.Layout = {
            Options = "caps:swapescape";
            ResetOldOptions = true;
          };
          kcminputrc.Mouse = {
            X11LibInputXAccelProfileFlat = true;
          };
          katerc."KTextEditor Renderer"."Color Theme" = "Catppuccin Mocha";
          plasma-localerc.Formats.LANG = "en_ZA.UTF-8";

          # Window rules matching Niri (desktops, opacity, floating geometry) + KDE app opacity.
          # KWin 6 reads [General] Order when present; keep Order, rules, and count in sync.
          kwinrulesrc.General = {
            count = builtins.length kwinRuleOrder;
            rules = lib.concatStringsSep "," kwinRuleOrder;
            Order = lib.concatStringsSep "," kwinRuleOrder;
          };
          kwinrulesrc."niri-floating-terms-calc" = {
            Description = "Niri mirror: kitty + qalculate-gtk (60x80 centered, 90% opacity)";
            opacityactive = 90;
            opacityactiverule = 2;
            opacityinactive = 90;
            opacityinactiverule = 2;
            placement = 4;
            placementrule = 3;
            size = "1152,864";
            sizerule = 3;
            wmclass = "^(kitty|qalculate-gtk)$";
            wmclasscomplete = false;
            wmclassmatch = 3;
          };
          kwinrulesrc."niri-tiled-opacity" = {
            Description = "Niri mirror: anki + Nautilus + kate (90% opacity)";
            opacityactive = 90;
            opacityactiverule = 2;
            opacityinactive = 90;
            opacityinactiverule = 2;
            wmclass = "^(anki|org\\.gnome\\.Nautilus|org\\.kde\\.kate)$";
            wmclasscomplete = false;
            wmclassmatch = 3;
          };
          kwinrulesrc."niri-browser" = {
            Description = "Niri mirror: Brave + Chrome on Browser";
            desktops = "Desktop_1";
            desktopsrule = 3;
            wmclass = "^(brave-browser|google-chrome)$";
            wmclasscomplete = false;
            wmclassmatch = 3;
          };
          kwinrulesrc."niri-desk" = {
            Description = "Niri mirror: Obsidian + qutebrowser + qute-* + Cursor on Desk (max, 90% opacity)";
            desktops = "Desktop_2";
            desktopsrule = 3;
            maximizehoriz = true;
            maximizehorizrule = 3;
            maximizevert = true;
            maximizevertrule = 3;
            opacityactive = 90;
            opacityactiverule = 2;
            opacityinactive = 90;
            opacityinactiverule = 2;
            wmclass = "^(md\\.obsidian\\.Obsidian|md\\.Obsidian|obsidian|org\\.qutebrowser\\.qutebrowser|qute-.*|[Cc]ursor)$";
            wmclasscomplete = false;
            wmclassmatch = 3;
          };
          kwinrulesrc."niri-drawr-opacity" = {
            Description = "Niri mirror: kitty-drawr + vesktop + grok-bot on Drawr (90% opacity)";
            desktops = "Desktop_3";
            desktopsrule = 3;
            opacityactive = 90;
            opacityactiverule = 2;
            opacityinactive = 90;
            opacityinactiverule = 2;
            wmclass = "^(kitty-drawr|vesktop|grok-bot)$";
            wmclasscomplete = false;
            wmclassmatch = 3;
          };
          kwinrulesrc."niri-drawr-steam" = {
            Description = "Niri mirror: Steam on Drawr";
            desktops = "Desktop_3";
            desktopsrule = 3;
            wmclass = "^steam$";
            wmclasscomplete = false;
            wmclassmatch = 3;
          };
          kwinrulesrc."db7bd38e-f124-4fa7-8109-c20999584e48" = {
            Description = "Application settings for org.kde.konsole";
            opacityactive = 90;
            opacityactiverule = 2;
            opacityinactive = 75;
            opacityinactiverule = 2;
            wmclass = "konsole org.kde.konsole";
            wmclasscomplete = true;
            wmclassmatch = 1;
          };
          kwinrulesrc."39f71359-d2dc-47bc-bd94-84b57fbf7a65" = {
            Description = "Application settings for org.kde.dolphin";
            opacityactive = 90;
            opacityactiverule = 2;
            opacityinactive = 80;
            opacityinactiverule = 2;
            wmclass = "dolphin org.kde.dolphin";
            wmclasscomplete = true;
            wmclassmatch = 1;
          };
          kwinrulesrc."086d49aa-4a6d-401c-b1a7-09799ee1306b" = {
            Description = "Application settings for org.kde.okular";
            opacityactive = 90;
            opacityactiverule = 2;
            opacityinactive = 80;
            opacityinactiverule = 2;
            wmclass = "okular org.kde.okular";
            wmclasscomplete = true;
            wmclassmatch = 1;
          };
        };
      };
    };
}
