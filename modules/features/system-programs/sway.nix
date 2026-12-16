{ self, inputs, ... }: {

  flake.nixosModules.sway =
    {
      pkgs,
      lib,
      config,
      ...
    }:
    let
      # core imports this. Do not also import it from a host.
      # Unison has plasma next to it. Lean hosts keep qt6ct / gtk.
      plasma = config.services.desktopManager.plasma6.enable;
      ksecretd = lib.getExe' pkgs.kdePackages.kwallet "ksecretd";
      kded6 = lib.getExe' pkgs.kdePackages.kded "kded6";
      polkitAgent = "${pkgs.kdePackages.polkit-kde-agent-1}/libexec/polkit-kde-authentication-agent-1";
      pamInit = "${pkgs.kdePackages.kwallet-pam}/libexec/pam_kwallet_init";
      swaymsg = "${pkgs.sway}/bin/swaymsg";
      raw = self.lib.theme.raw;
      swaylockConf = pkgs.writeText "swaylock.config" ''
        ignore-empty-password
        color=${raw.base}
        inside-color=${raw.base}
        inside-clear-color=${raw.base}
        inside-caps-lock-color=${raw.base}
        inside-ver-color=${raw.base}
        inside-wrong-color=${raw.base}
        key-hl-color=${raw.green}
        bs-hl-color=${raw.red}
        caps-lock-key-hl-color=${raw.peach}
        caps-lock-bs-hl-color=${raw.red}
        layout-bg-color=${raw.base}
        layout-border-color=${raw.base}
        layout-text-color=${raw.text}
        line-color=${raw.base}
        line-clear-color=${raw.base}
        line-caps-lock-color=${raw.base}
        line-ver-color=${raw.base}
        line-wrong-color=${raw.base}
        ring-color=${raw.mauve}
        ring-clear-color=${raw.yellow}
        ring-caps-lock-color=${raw.peach}
        ring-ver-color=${raw.blue}
        ring-wrong-color=${raw.red}
        separator-color=${raw.base}
        text-color=${raw.text}
        text-clear-color=${raw.text}
        text-caps-lock-color=${raw.text}
        text-ver-color=${raw.text}
        text-wrong-color=${raw.text}
      '';
      plasmaHook = pkgs.writeShellScript "sway-plasma-hook" ''
        # ksecretd owns org.freedesktop.secrets. Do not also start gnome-keyring.
        ${ksecretd} &
        # kded6 syncs kdeglobals (color, icons, gtk) without plasmashell.
        ${kded6} &
        ${polkitAgent} &
        # Inherits PAM_KWALLET* from the ly/login session. systemd would drop them.
        ${pamInit} &
        if [ -f "$HOME/.wallpaper" ]; then
          ${swaymsg} output '*' bg "$HOME/.wallpaper" fill
        fi
        wait
      '';
    in
    {
      programs.sway = {
        enable = true;
        package = self.packages.${pkgs.stdenv.hostPlatform.system}.mySway;
        wrapperFeatures.gtk = true;
        extraPackages = with pkgs; [
          slurp
          grim
          waybar
          (writeShellScriptBin "makoctl" ''exec ${mako}/bin/makoctl "$@"'')
        ];
        extraSessionCommands = ''
          export QT_QPA_PLATFORM="wayland;xcb"
          export QT_SCALE_FACTOR=1
          export QT_AUTO_SCREEN_SCALE_FACTOR=0
          export GDK_SCALE=1
          export GDK_DPI_SCALE=1
          export GTK_USE_PORTAL=1
          export NIXOS_OZONE_WL=1
        ''
        + (
          if plasma then
            ''
              export QT_QPA_PLATFORMTHEME=kde
              export QT_WAYLAND_DISABLE_WINDOWDECORATION=1
              export GTK_THEME=Breeze
              export XCURSOR_THEME=breeze_cursors
              export XCURSOR_SIZE=48
            ''
          else
            ''
              export QT_QPA_PLATFORMTHEME=qt6ct
              export GTK_THEME=adw-gtk3-dark
              export GTK_ICON_THEME=Tela-circle-dark
            ''
        );
      };

      # programs.sway reads this path by default when sway gets no -c flag.
      # mySway is a wrap, not the override-chained swayPackage the module builds
      # internally, so force the path straight at our baked config.
      environment.etc."sway/config".source =
        lib.mkForce "${self.packages.${pkgs.stdenv.hostPlatform.system}.mySwayConfig}";

      # kde portal Screenshot/ScreenCast/GlobalShortcuts need kwin. Pin those away.
      xdg.portal.extraPortals = [ pkgs.xdg-desktop-portal-wlr ];
      xdg.portal.config.sway = lib.mkForce (
        if plasma then
          {
            default = [
              "kde"
              "gtk"
              "wlr"
            ];
            "org.freedesktop.impl.portal.Secret" = [ "kwallet" ];
            "org.freedesktop.impl.portal.Settings" = [ "kde" ];
            "org.freedesktop.impl.portal.FileChooser" = [ "kde" ];
            "org.freedesktop.impl.portal.AppChooser" = [ "kde" ];
            "org.freedesktop.impl.portal.Print" = [ "kde" ];
            "org.freedesktop.impl.portal.Access" = [ "kde" ];
            "org.freedesktop.impl.portal.Account" = [ "kde" ];
            "org.freedesktop.impl.portal.Email" = [ "kde" ];
            "org.freedesktop.impl.portal.Inhibit" = [ "kde" ];
            "org.freedesktop.impl.portal.DynamicLauncher" = [ "kde" ];
            "org.freedesktop.impl.portal.Background" = [ "kde" ];
            "org.freedesktop.impl.portal.Clipboard" = [ "kde" ];
            "org.freedesktop.impl.portal.Usb" = [ "kde" ];
            "org.freedesktop.impl.portal.ScreenCast" = [ "wlr" ];
            "org.freedesktop.impl.portal.Screenshot" = [ "wlr" ];
            "org.freedesktop.impl.portal.Notification" = [ "gtk" ];
            "org.freedesktop.impl.portal.Wallpaper" = [ "gtk" ];
            "org.freedesktop.impl.portal.GlobalShortcuts" = [ "gtk" ];
            "org.freedesktop.impl.portal.RemoteDesktop" = [ "wlr" ];
            "org.freedesktop.impl.portal.InputCapture" = [ "wlr" ];
          }
        else
          {
            default = [
              "wlr"
              "gtk"
            ];
          }
      );
      environment.systemPackages = [
        (lib.hiPrio (
          pkgs.writeShellScriptBin "swaylock" ''
            exec ${lib.getExe pkgs.swaylock} --config ${swaylockConf} "$@"
          ''
        ))
      ];

      # gnome-keyring's dbus service owns org.freedesktop.secrets. KWallet cannot.
      services.gnome.gnome-keyring.enable = lib.mkIf plasma (lib.mkForce false);
      services.gnome.gcr-ssh-agent.enable = lib.mkIf plasma true;

      systemd.packages = lib.mkIf plasma [ pkgs.kdePackages.kwallet-pam ];
      environment.etc."sway/config.d/plasma.conf" = lib.mkIf plasma {
        source = pkgs.writeText "sway-plasma.conf" ''
          exec ${plasmaHook}
        '';
      };
    };

  perSystem =
    { pkgs, lib, ... }:
    let
      c = self.lib.theme.colors;
      f = self.lib.theme.fonts;
      kitty = lib.getExe pkgs.kitty;
      myFuzzel = lib.getExe self.packages.${pkgs.stdenv.hostPlatform.system}.myFuzzel;
      makoConfig = pkgs.writeText "mako-config" ''
        font=${f.mono} 10
        background-color=${c.base}
        text-color=${c.text}
        border-color=${c.mauve}
        border-size=2
        border-radius=0
        icon-border-radius=0
        progress-color=over ${c.mauve}
        # Apps often send expire=0. Ignore that and use these.
        ignore-timeout=1
        default-timeout=5000

        [urgency=low]
        default-timeout=3000

        [urgency=normal]
        default-timeout=5000

        [urgency=critical]
        default-timeout=15000
      '';
      grim = lib.getExe pkgs.grim;
      slurp = lib.getExe pkgs.slurp;
      waybar = lib.getExe pkgs.waybar;
      mako = lib.getExe pkgs.mako;
      makoctl = "${pkgs.mako}/bin/makoctl";
      makoHint = pkgs.writeShellApplication {
        name = "waybar-mako";
        runtimeInputs = [
          pkgs.mako
          pkgs.coreutils
          pkgs.gnugrep
        ];
        text = ''
          n=0
          if out=$(makoctl list 2>/dev/null); then
            n=$(printf '%s\n' "$out" | grep -c '"id"' || true)
          fi
          if [ "$n" -gt 0 ]; then
            printf '{"text":"","class":"unread","alt":"unread","tooltip":"%s notification(s)"}\n' "$n"
          else
            printf '{"text":"","class":"empty","alt":"empty","tooltip":"no notifications"}\n'
          fi
        '';
      };
      wpctl = "${pkgs.wireplumber}/bin/wpctl";
      brightnessctl = lib.getExe pkgs.brightnessctl;
      swaymsg = "${pkgs.sway}/bin/swaymsg";
      inhibit = "${pkgs.systemd}/bin/systemd-inhibit";
      sleepBin = "${pkgs.coreutils}/bin/sleep";
      dropboxSvg = pkgs.writeText "dropbox.svg" ''
        <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64">
          <rect width="64" height="64" fill="${c.base}"/>
          <rect x="1" y="1" width="62" height="62" fill="none" stroke="${c.mauve}" stroke-width="2"/>
          <g transform="translate(10.5,12) scale(1)" fill="#0061FF">
            <path d="M12.5 0L0 8.1l8.6 6.9L21.5 7zM0 21.9l12.5 8.1L21.5 23l-8.9-6.9zM21.5 23l8.9 7 12.6-8.1-8.6-6.9zM43 8.1L30.4 0 21.5 7l8.9 6.9zM21.6 24.7l-9.1 7.3-3.4-2.2v2.4l12.5 7.5 12.5-7.5v-2.4l-3.4 2.2z"/>
          </g>
        </svg>
      '';
      dropboxIcon =
        pkgs.runCommand "dropbox-icon.png"
          {
            nativeBuildInputs = [ pkgs.librsvg ];
          }
          ''
            ${pkgs.librsvg}/bin/rsvg-convert -w 256 -h 256 -o "$out" ${dropboxSvg}
          '';
      sessionApps = pkgs.writeShellScript "sway-session-apps" ''
        export PATH="/etc/profiles/per-user/$USER/bin:$HOME/.nix-profile/bin:$PATH"
        if command -v dropbox >/dev/null 2>&1; then
          dropbox &
        fi
        if command -v grok-bot >/dev/null 2>&1; then
          grok-bot &
        fi
        wait
      '';

      waybarConfig = pkgs.writeText "waybar-config" ''
        {
          "layer": "top",
          "position": "right",
          "width": 56,
          "spacing": 4,
          "modules-left": ["sway/workspaces", "cpu", "memory"],
          "modules-center": ["clock"],
          "modules-right": ["custom/dropbox", "custom/notifications", "network", "bluetooth", "battery"],
          "sway/workspaces": {
            "disable-scroll": true,
            "all-outputs": true,
            "format": "{icon}",
            "tooltip-format": "{name}",
            "persistent-workspaces": {
              "Browser": [],
              "Desk": [],
              "Drawr": []
            },
            "format-icons": {
              "Browser": "",
              "Desk": "",
              "Drawr": "",
              "default": ""
            }
          },
          "cpu": {
            "format": "",
            "interval": 5,
            "tooltip-format": "CPU {usage}%",
            "states": {
              "green": 20,
              "yellow": 40,
              "orange": 60,
              "red": 80
            }
          },
          "memory": {
            "format": "",
            "interval": 5,
            "tooltip-format": "RAM {percentage}%",
            "states": {
              "green": 20,
              "yellow": 40,
              "orange": 60,
              "red": 80
            }
          },
          "clock": {
            "format": "{:%H\n%M}",
            "tooltip-format": "{:%Y-%m-%d %a}"
          },
          "custom/notifications": {
            "exec": "${makoHint}/bin/waybar-mako",
            "interval": 2,
            "return-type": "json",
            "on-click": "${makoctl} dismiss -a",
            "on-click-right": "${makoctl} restore",
            "format": "{text}"
          },
          "network": {
            "format-wifi": "",
            "format-ethernet": "",
            "format-disconnected": "",
            "tooltip-format": "{ifname} {essid} {ipaddr}"
          },
          "bluetooth": {
            "format": "",
            "format-off": "",
            "format-disabled": "",
            "format-connected": "",
            "tooltip-format": "{status}"
          },
          "battery": {
            "format": "{icon}",
            "format-charging": "",
            "format-icons": ["", "", "", "", ""],
            "tooltip-format": "{capacity}%"
          },
          "custom/dropbox": {
            "format": "",
            "tooltip": "Dropbox",
            "on-click": "dropbox"
          }
        }
      '';

      waybarStyle = pkgs.writeText "waybar-style.css" ''
        * {
          font-family: "${f.mono}", "${f.sans}", sans-serif;
          font-size: 14px;
          min-height: 0;
        }
        window#waybar { background: ${c.mantle}; color: ${c.mauve}; border: none; }
        tooltip { background: ${c.base}; color: ${c.text}; border: 1px solid ${c.mauve}; }
        #workspaces, #workspaces button, #workspaces button label {
          font-size: 28px; min-height: 28px; min-width: 28px;
        }
        #workspaces button {
          padding: 8px 0; margin: 2px 4px; color: ${c.overlay0};
          background: transparent; border: none; border-radius: 8px;
        }
        #workspaces button.visible { color: ${c.mauve}; }
        #workspaces button.focused, #workspaces button.active {
          color: ${c.mantle}; background: ${c.mauve};
        }
        #workspaces button.urgent { color: ${c.mantle}; background: ${c.red}; }
        #cpu, #cpu label, #memory, #memory label, #network, #bluetooth, #battery, #custom-notifications { font-size: 28px; }
        #clock { font-size: 14px; }
        #cpu, #cpu label, #memory, #memory label {
          font-size: 28px; min-height: 28px; min-width: 28px;
          color: ${c.blue}; padding: 8px 0; margin: 2px 4px;
        }
        #cpu.green, #cpu.green label, #memory.green, #memory.green label { color: ${c.green}; }
        #cpu.yellow, #cpu.yellow label, #memory.yellow, #memory.yellow label { color: ${c.yellow}; }
        #cpu.orange, #cpu.orange label, #memory.orange, #memory.orange label { color: ${c.peach}; }
        #cpu.red, #cpu.red label, #memory.red, #memory.red label { color: ${c.red}; }
        #clock, #network, #bluetooth, #battery, #custom-notifications {
          padding: 8px 0; margin: 2px 4px; color: ${c.mauve};
        }
        #network.disconnected, #battery.critical, #bluetooth.off, #bluetooth.disabled { color: ${c.red}; }
        #custom-notifications.empty { color: ${c.overlay0}; }
        #custom-notifications.unread { color: ${c.yellow}; }
        #custom-dropbox {
          min-width: 36px;
          min-height: 36px;
          margin: 4px 0;
          padding: 0;
          background-image: url("${dropboxIcon}");
          background-size: 32px 32px;
          background-repeat: no-repeat;
          background-position: center;
          background-color: ${c.base};
          border-radius: 0;
        }
      '';

      waybarDir = pkgs.runCommand "my-waybar" { } ''
        mkdir -p $out
        cp ${waybarConfig} $out/config
        cp ${waybarStyle} $out/style.css
      '';

      swayConfig = pkgs.writeText "sway-config" ''
        include /etc/sway/config.d/*
        font pango:${f.mono} 10
        floating_modifier Mod4
        default_border pixel 3
        default_floating_border pixel 3
        gaps inner 4
        gaps outer 0
        smart_gaps off
        focus_follows_mouse yes
        mouse_warping container
        output * bg ${c.mantle} solid_color
        set $mod Mod4
        set $term ${kitty}
        set $menu ${myFuzzel}
        set $bg ${c.mantle}
        set $surface ${c.base}
        set $accent ${c.mauve}
        client.focused          $accent $bg $accent $accent $accent
        client.focused_inactive $surface $bg $surface $surface $surface
        client.unfocused        $surface $bg $surface $surface $surface
        client.urgent           $accent $bg $accent $accent $accent
        output eDP-1 scale 1
        output HDMI-A-1 scale 1
        output HDMI-A-2 scale 1
        output DP-1 scale 1
        output DP-2 scale 1
        output DP-3 scale 1
        input type:keyboard {
          xkb_layout us
          xkb_options caps:swapescape,compose:ralt,numpad:mac
        }
        input type:touchpad {
          tap enabled
          natural_scroll enabled
          accel_profile adaptive
          pointer_accel 0.2
        }
        set $wsH Browser
        set $wsJ Desk
        set $wsK Drawr
        workspace $wsH
        workspace_layout tabbed
        workspace $wsJ
        workspace_layout tabbed
        workspace $wsK
        workspace_layout tabbed
        workspace $wsH
        assign [app_id="^brave-browser$"] $wsH
        assign [app_id="^google-chrome$"] $wsH
        assign [app_id="^md\.obsidian\.Obsidian$"] $wsJ
        assign [app_id="^md\.Obsidian$"] $wsJ
        assign [app_id="^org\.qutebrowser\.qutebrowser$"] $wsJ
        assign [app_id="^qute-"] $wsJ
        assign [app_id="^cursor$"] $wsJ
        assign [app_id="^kitty-drawr$"] $wsK
        assign [app_id="^vesktop$"] $wsK
        assign [app_id="^grok-bot$"] $wsK
        assign [app_id="^steam$"] $wsK
        assign [class="^steam$"] $wsK
        for_window [app_id="^mpv$"] floating enable
        for_window [app_id="^imv$"] floating enable
        for_window [app_id="^anki$"] floating disable, opacity set 0.90
        for_window [app_id="^org\.gnome\.Nautilus$"] floating disable, opacity set 0.90
        for_window [app_id="^org\.kde\.kate$"] floating disable, opacity set 0.90
        for_window [app_id="^kitty$"] floating enable, resize set width 60 ppt height 80 ppt, move position center, opacity set 0.90
        for_window [app_id="^qalculate-gtk$"] floating enable, resize set width 60 ppt height 80 ppt, move position center, opacity set 0.90
        for_window [app_id="^brave-browser$"] focus
        for_window [app_id="^google-chrome$"] focus
        for_window [app_id="^md\.obsidian\.Obsidian$"] opacity set 0.90, focus
        for_window [app_id="^md\.Obsidian$"] opacity set 0.90, focus
        for_window [app_id="^org\.qutebrowser\.qutebrowser$"] opacity set 0.90, focus
        for_window [app_id="^qute-"] opacity set 0.90, focus
        for_window [app_id="^cursor$"] opacity set 0.90, focus
        for_window [app_id="^kitty-drawr$"] floating disable, opacity set 0.90, focus
        for_window [app_id="^vesktop$"] floating disable, opacity set 0.90
        for_window [app_id="^grok-bot$"] floating disable, opacity set 0.90
        bindsym Print exec ${grim} -g "$(${slurp})" "$HOME/Pictures/shot-$(date +%Y%m%d-%H%M%S).png"
        bindsym $mod+Return exec $term
        bindsym $mod+Shift+Return workspace $wsK; exec $term --class kitty-drawr
        bindsym $mod+d exec $menu
        bindsym $mod+Alt+l exec swaylock
        bindsym $mod+F1 exec $term python
        bindsym $mod+F2 exec $term yazi
        bindsym $mod+F3 exec qalculate-gtk
        bindsym $mod+F4 exec grok-bot
        bindsym $mod+F5 exec qutebrowser
        bindsym $mod+F6 exec brave
        bindsym $mod+F7 exec google-chrome
        bindsym $mod+F9 exec obsidian
        bindsym $mod+F10 exec cursor
        bindsym $mod+F11 exec $term --hold quarto
        bindsym $mod+F12 exec $term btop
        bindsym $mod+e exec nautilus
        bindsym $mod+q kill
        bindsym $mod+Shift+q exec ${swaymsg} exit
        bindsym $mod+Shift+r reload
        bindsym $mod+c move position center
        bindsym $mod+h focus left
        bindsym $mod+l focus right
        bindsym $mod+Left focus left
        bindsym $mod+Right focus right
        bindsym $mod+Ctrl+h move left
        bindsym $mod+Ctrl+l move right
        bindsym $mod+Ctrl+Left move left
        bindsym $mod+Ctrl+Right move right
        bindsym $mod+k workspace prev
        bindsym $mod+j workspace next
        bindsym $mod+Up workspace prev
        bindsym $mod+Down workspace next
        bindsym $mod+Ctrl+k move container to workspace prev; workspace prev
        bindsym $mod+Ctrl+j move container to workspace next; workspace next
        bindsym $mod+Ctrl+Up move container to workspace prev; workspace prev
        bindsym $mod+Ctrl+Down move container to workspace next; workspace next
        bindsym $mod+1 workspace $wsH
        bindsym $mod+2 workspace $wsJ
        bindsym $mod+3 workspace $wsK
        bindsym $mod+4 workspace 4
        bindsym $mod+5 workspace 5
        bindsym $mod+6 workspace 6
        bindsym $mod+7 workspace 7
        bindsym $mod+8 workspace 8
        bindsym $mod+9 workspace 9
        bindsym $mod+0 workspace 10
        bindsym $mod+Shift+1 move container to workspace $wsH
        bindsym $mod+Shift+2 move container to workspace $wsJ
        bindsym $mod+Shift+3 move container to workspace $wsK
        bindsym $mod+Shift+4 move container to workspace 4
        bindsym $mod+Shift+5 move container to workspace 5
        bindsym $mod+Shift+6 move container to workspace 6
        bindsym $mod+Shift+7 move container to workspace 7
        bindsym $mod+Shift+8 move container to workspace 8
        bindsym $mod+Shift+9 move container to workspace 9
        bindsym $mod+Shift+0 move container to workspace 10
        bindsym $mod+space floating toggle
        bindsym $mod+Alt+space focus mode_toggle
        bindsym $mod+minus resize shrink width 10 ppt
        bindsym $mod+equal resize grow width 10 ppt
        bindsym $mod+v resize set width 50 ppt
        bindsym $mod+Alt+v resize set width 30 ppt
        bindsym $mod+Shift+v resize set width 70 ppt
        bindsym $mod+Ctrl+v resize set width 80 ppt
        bindsym $mod+Alt+f resize set width 100 ppt
        bindsym $mod+f layout toggle tabbed splith
        bindsym $mod+Shift+f fullscreen toggle
        bindsym XF86AudioRaiseVolume exec ${wpctl} set-volume @DEFAULT_AUDIO_SINK@ 0.05+
        bindsym XF86AudioLowerVolume exec ${wpctl} set-volume @DEFAULT_AUDIO_SINK@ 0.05-
        bindsym XF86AudioMute exec ${wpctl} set-mute @DEFAULT_AUDIO_SINK@ toggle
        bindsym XF86AudioMicMute exec ${wpctl} set-mute @DEFAULT_AUDIO_SOURCE@ toggle
        bindsym XF86MonBrightnessUp exec ${brightnessctl} --class=backlight set +5%
        bindsym XF86MonBrightnessDown exec ${brightnessctl} --class=backlight set 5%-
        # logind suspends on lid close. This inhibitor is sway-only. Plasma is unchanged.
        exec ${inhibit} --what=handle-lid-switch --who=sway --why=lid --mode=block ${sleepBin} infinity
        exec ${sessionApps}
        exec ${mako} --config ${makoConfig}
        exec ${waybar} -c ${waybarDir}/config -s ${waybarDir}/style.css
      '';
    in
    {
      packages.mySwayConfig = swayConfig;
      packages.myWaybar = waybarDir;
      # Bakes the config path into the binary itself, same role as
      # niri.nix's myNiri wrap. No wrappers.sway exists upstream, so this
      # goes through the generic wrapPackage primitive instead of a
      # premade per-program wrapper.
      packages.mySway = inputs.wrapper-modules.lib.wrapPackage {
        inherit pkgs;
        package = pkgs.sway;
        flags."--config" = swayConfig;
        passthru.providedSessions = [ "sway" ];
      };
    };
}
