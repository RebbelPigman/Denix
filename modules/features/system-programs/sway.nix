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
      swaylockConf = pkgs.writeText "swaylock.config" ''
        ignore-empty-password
        color=1e1e2e
        inside-color=1e1e2e
        inside-clear-color=1e1e2e
        inside-caps-lock-color=1e1e2e
        inside-ver-color=1e1e2e
        inside-wrong-color=1e1e2e
        key-hl-color=a6e3a1
        bs-hl-color=f38ba8
        caps-lock-key-hl-color=fab387
        caps-lock-bs-hl-color=f38ba8
        layout-bg-color=1e1e2e
        layout-border-color=1e1e2e
        layout-text-color=cdd6f4
        line-color=1e1e2e
        line-clear-color=1e1e2e
        line-caps-lock-color=1e1e2e
        line-ver-color=1e1e2e
        line-wrong-color=1e1e2e
        ring-color=cba6f7
        ring-clear-color=f9e2af
        ring-caps-lock-color=fab387
        ring-ver-color=89b4fa
        ring-wrong-color=f38ba8
        separator-color=1e1e2e
        text-color=cdd6f4
        text-clear-color=cdd6f4
        text-caps-lock-color=cdd6f4
        text-ver-color=cdd6f4
        text-wrong-color=cdd6f4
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
        extraSessionCommands =
          if plasma then
            ''
              export QT_QPA_PLATFORMTHEME=kde
              export QT_QPA_PLATFORM="wayland;xcb"
              export QT_WAYLAND_DISABLE_WINDOWDECORATION=1
              export QT_SCALE_FACTOR=1
              export QT_AUTO_SCREEN_SCALE_FACTOR=0
              export GDK_SCALE=1
              export GDK_DPI_SCALE=1
              export GTK_THEME=Breeze
              export GTK_USE_PORTAL=1
              export NIXOS_OZONE_WL=1
              export XCURSOR_THEME=breeze_cursors
              export XCURSOR_SIZE=48
            ''
          else
            ''
              export QT_QPA_PLATFORMTHEME=qt6ct
              export QT_QPA_PLATFORM="wayland;xcb"
              export QT_SCALE_FACTOR=1
              export QT_AUTO_SCREEN_SCALE_FACTOR=0
              export GDK_SCALE=1
              export GDK_DPI_SCALE=1
              export GTK_THEME=adw-gtk3-dark
              export GTK_ICON_THEME=Tela-circle
              export GTK_USE_PORTAL=1
              export NIXOS_OZONE_WL=1
            '';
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
        pkgs.tela-circle-icon-theme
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
      kitty = lib.getExe pkgs.kitty;
      myFuzzel = lib.getExe self.packages.${pkgs.stdenv.hostPlatform.system}.myFuzzel;
      makoConfig = pkgs.writeText "mako-config" ''
        font=BlexMono Nerd Font Mono 10
        background-color=#1e1e23
        text-color=#cdd6f4
        border-color=#cba6f7
        border-size=2
        border-radius=0
        icon-border-radius=0
        progress-color=over #cba6f7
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
          <rect width="64" height="64" fill="#1e1e23"/>
          <rect x="1" y="1" width="62" height="62" fill="none" stroke="#cba6f7" stroke-width="2"/>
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
              "Browse": [],
              "Desk": [],
              "Drawr": []
            },
            "format-icons": {
              "Browse": "",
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
          font-family: "BlexMono Nerd Font Mono", "BlexMono Nerd Font", sans-serif;
          font-size: 14px;
          min-height: 0;
        }
        window#waybar { background: #181825; color: #cba6f7; border: none; }
        tooltip { background: #1e1e2e; color: #cdd6f4; border: 1px solid #cba6f7; }
        #workspaces, #workspaces button, #workspaces button label {
          font-size: 28px; min-height: 28px; min-width: 28px;
        }
        #workspaces button {
          padding: 8px 0; margin: 2px 4px; color: #6c7086;
          background: transparent; border: none; border-radius: 8px;
        }
        #workspaces button.visible { color: #cba6f7; }
        #workspaces button.focused, #workspaces button.active {
          color: #181825; background: #cba6f7;
        }
        #workspaces button.urgent { color: #181825; background: #f38ba8; }
        #cpu, #cpu label, #memory, #memory label, #network, #bluetooth, #battery, #custom-notifications { font-size: 28px; }
        #clock { font-size: 14px; }
        #cpu, #cpu label, #memory, #memory label {
          font-size: 28px; min-height: 28px; min-width: 28px;
          color: #89b4fa; padding: 8px 0; margin: 2px 4px;
        }
        #cpu.green, #cpu.green label, #memory.green, #memory.green label { color: #a6e3a1; }
        #cpu.yellow, #cpu.yellow label, #memory.yellow, #memory.yellow label { color: #f9e2af; }
        #cpu.orange, #cpu.orange label, #memory.orange, #memory.orange label { color: #fab387; }
        #cpu.red, #cpu.red label, #memory.red, #memory.red label { color: #f38ba8; }
        #clock, #network, #bluetooth, #battery, #custom-notifications {
          padding: 8px 0; margin: 2px 4px; color: #cba6f7;
        }
        #network.disconnected, #battery.critical, #bluetooth.off, #bluetooth.disabled { color: #f38ba8; }
        #custom-notifications.empty { color: #6c7086; }
        #custom-notifications.unread { color: #f9e2af; }
        #custom-dropbox {
          min-width: 36px;
          min-height: 36px;
          margin: 4px 0;
          padding: 0;
          background-image: url("${dropboxIcon}");
          background-size: 32px 32px;
          background-repeat: no-repeat;
          background-position: center;
          background-color: #1e1e23;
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
        font pango:BlexMono Nerd Font Mono 10
        floating_modifier Mod4
        default_border pixel 3
        default_floating_border pixel 3
        gaps inner 4
        gaps outer 0
        smart_gaps off
        focus_follows_mouse yes
        mouse_warping container
        output * bg #181825 solid_color
        set $mod Mod4
        set $term ${kitty}
        set $menu ${myFuzzel}
        set $bg #181825
        set $surface #1e1e2e
        set $accent #cba6f7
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
        set $wsH Browse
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
        assign [app_id="^org.qutebrowser.qutebrowser$"] $wsH
        assign [app_id="^md.obsidian.Obsidian$"] $wsJ
        assign [app_id="^md.Obsidian$"] $wsJ
        assign [app_id="^qute-"] $wsJ
        assign [app_id="^kitty-drawr$"] $wsK
        assign [app_id="^steam$"] $wsK
        assign [app_id="^vesktop$"] $wsK
        for_window [app_id="^brave-browser$"] focus
        for_window [app_id="^google-chrome$"] focus
        for_window [app_id="^org.qutebrowser.qutebrowser$"] focus
        for_window [app_id="^md.obsidian.Obsidian$"] focus
        for_window [app_id="^md.Obsidian$"] focus
        for_window [app_id="^qute-"] focus
        for_window [app_id="^kitty-drawr$"] floating disable, focus
        for_window [app_id="^kitty$"] floating enable, resize set width 60 ppt height 80 ppt, move position center
        for_window [app_id="^org.gnome.Nautilus$"] floating enable, resize set width 60 ppt height 80 ppt, move position center
        for_window [app_id="^qalculate-gtk$"] floating enable, resize set width 60 ppt height 80 ppt, move position center
        for_window [app_id="^anki$"] floating enable, resize set width 60 ppt height 80 ppt, move position center
        for_window [app_id="^mpv$"] floating enable
        for_window [app_id="^imv$"] floating enable
        bindsym $mod+Return exec $term
        bindsym $mod+Shift+Return workspace $wsK; exec $term --class kitty-drawr
        bindsym $mod+Alt+Return exec qalculate-gtk
        bindsym $mod+d exec $menu
        bindsym $mod+b exec brave
        bindsym $mod+Alt+b exec qutebrowser
        bindsym $mod+Ctrl+b exec google-chrome
        bindsym $mod+e exec nautilus
        bindsym $mod+i exec obsidian
        bindsym $mod+q kill
        bindsym $mod+Shift+q exec ${swaymsg} exit
        bindsym $mod+Shift+r reload
        bindsym $mod+h focus left
        bindsym $mod+j focus down
        bindsym $mod+k focus up
        bindsym $mod+l focus right
        bindsym $mod+Ctrl+h move left
        bindsym $mod+Ctrl+j move down
        bindsym $mod+Ctrl+k move up
        bindsym $mod+Ctrl+l move right
        bindsym $mod+Alt+h workspace $wsH
        bindsym $mod+Alt+j workspace $wsJ
        bindsym $mod+Alt+k workspace $wsK
        bindsym $mod+Ctrl+Alt+h move container to workspace $wsH
        bindsym $mod+Ctrl+Alt+j move container to workspace $wsJ
        bindsym $mod+Ctrl+Alt+k move container to workspace $wsK
        bindsym $mod+space floating toggle
        bindsym $mod+Alt+space focus mode_toggle
        bindsym $mod+f fullscreen toggle
        bindsym $mod+minus resize shrink width 20 ppt
        bindsym $mod+equal resize grow width 20 ppt
        bindsym $mod+1 workspace $wsH
        bindsym $mod+2 workspace $wsJ
        bindsym $mod+3 workspace $wsK
        bindsym $mod+Shift+1 move container to workspace $wsH
        bindsym $mod+Shift+2 move container to workspace $wsJ
        bindsym $mod+Shift+3 move container to workspace $wsK
        bindsym $mod+F1 exec $term python
        bindsym $mod+F2 workspace $wsK; exec env HERMES_HOME=$HOME/Hermes $term --class kitty-drawr hermes
        bindsym $mod+F3 exec $term yazi
        bindsym $mod+F4 exec $term
        bindsym $mod+F5 workspace $wsK; exec $term --class kitty-drawr --directory ~/Dropbox/Projects/Denix hermes chat --toolsets terminal,file
        bindsym $mod+F6 workspace $wsK; exec $term --class kitty-drawr --directory ~/Dropbox/Projects hermes -p programmer chat --toolsets terminal,file
        bindsym $mod+F7 workspace $wsK; exec $term --class kitty-drawr --directory ~/Dropbox/Obsidian hermes -p obsidian chat --toolsets terminal,file
        bindsym $mod+F8 workspace $wsK; exec $term --class kitty-drawr hermes chat
        bindsym $mod+F9 exec $term
        bindsym $mod+F10 exec $term htop
        bindsym $mod+F11 exec $term atop
        bindsym $mod+F12 exec $term btop
        bindsym Print exec ${grim} -g "$(${slurp})" "$HOME/Pictures/shot-$(date +%Y%m%d-%H%M%S).png"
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
