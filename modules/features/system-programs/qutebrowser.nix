{ self, inputs, ... }: {
  perSystem =
    { pkgs, lib, ... }:
    let
      qutebrowserConfig = pkgs.writeText "qutebrowser-config.py" ''
        config.load_autoconfig(False)

        # --- Vimium: unmapAll + whitelist. Normal mode only.
        c.bindings.default['normal'] = {}
        n = lambda k, cmd: config.bind(k, cmd, mode='normal')

        n('j', 'scroll down');   n('k', 'scroll up')
        n('h', 'scroll left');   n('l', 'scroll right')
        n('gg', 'scroll-to-perc 0'); n('G', 'scroll-to-perc')
        n('yy', 'yank')
        n('J', 'tab-next');      n('K', 'tab-prev')
        n('H', 'back');          n('L', 'forward')
        n('i', 'hint inputs --first'); n('I', 'mode-enter insert')
        n('f', 'hint');          n('F', 'hint all tab')
        n('o', 'navigate next'); n('O', 'navigate prev')
        n('a', 'navigate up');   n('A', 'open {url:domain}')

        # --- Chrome layer Vimium sat on. Without it there is no way to open/close/find.
        n(':', 'cmd-set-text :')
        n('<Escape>', 'clear-keychain ;; search ;; fullscreen --leave')
        n('<Ctrl-l>', 'cmd-set-text :open {url:pretty}')
        n('<Ctrl-t>', 'cmd-set-text -s :open -t')
        n('<Ctrl-w>', 'tab-close')
        n('<Ctrl-Shift-t>', 'undo')
        n('<Ctrl-Tab>', 'tab-next'); n('<Ctrl-Shift-Tab>', 'tab-prev')
        n('<Ctrl-f>', 'cmd-set-text /')
        n('<Ctrl-g>', 'search-next'); n('<Ctrl-Shift-g>', 'search-prev')
        n('<Ctrl-r>', 'reload');  n('<F5>', 'reload')
        n('<Ctrl-+>', 'zoom-in'); n('<Ctrl-->', 'zoom-out'); n('<Ctrl-0>', 'zoom')
        n('<Return>', 'selection-follow')
        n('<Ctrl-v>', 'mode-enter passthrough')

        # --- Hints: Rebb's Vimium CSS
        c.hints.chars = 'fdsajklghtuiorenmc'
        c.colors.hints.bg = '#cba6f7'
        c.colors.hints.fg = '#1e1e2e'
        c.colors.hints.match.fg = '#63547e'   # 60 % #1e1e2e over #cba6f7 (Vimium opacity 0.6)
        c.hints.border = '1px solid #1e1e2e'
        c.hints.radius = 3
        c.fonts.hints = 'bold 10pt BlexMono Nerd Font Mono'

        # --- Vimium exclusionRules (passKeys "") -> passthrough. Shift+Esc leaves.
        config.set('input.mode_override', 'passthrough', '*://mail.google.com/*')
        config.set('input.mode_override', 'passthrough', '*://localhost:8888/*')
        config.set('input.mode_override', 'passthrough', '*://127.0.0.1:8888/*')  # Lab binds 127.0.0.1

        # --- General
        c.url.searchengines = {
            'DEFAULT': 'https://duckduckgo.com/?q={}',
            'np': 'https://search.nixos.org/packages?query={}',
            'nw': 'https://wiki.nixos.org/index.php?search={}',
        }
        c.content.blocking.method = 'both'
        c.colors.webpage.preferred_color_scheme = 'dark'   # userstyles key off prefers-color-scheme
        c.fonts.default_family = 'BlexMono Nerd Font Mono'
        c.downloads.location.directory = '~/Downloads'

        # --- Tabs: vertical, left side, icons only (no title text)
        c.tabs.position = 'left'
        c.tabs.width = 44
        c.tabs.title.format = ""
        c.tabs.title.format_pinned = ""
        c.tabs.favicons.show = 'always'
        c.tabs.padding = {'top': 4, 'bottom': 4, 'left': 4, 'right': 4}

        # --- UI theme: Catppuccin Mocha
        # base #1e1e2e, mantle #181825, crust #11111b, surface0 #313244,
        # surface1 #45475a, overlay0 #6c7086, text #cdd6f4, subtext0 #a6adc8,
        # mauve #cba6f7, peach #fab387, green #a6e3a1, red #f38ba8,
        # yellow #f9e2af, blue #89b4fa, sky #89dceb.
        c.colors.completion.fg = '#cdd6f4'
        c.colors.completion.odd.bg = '#1e1e2e'
        c.colors.completion.even.bg = '#181825'
        c.colors.completion.category.fg = '#cba6f7'
        c.colors.completion.category.bg = '#181825'
        c.colors.completion.category.border.top = '#11111b'
        c.colors.completion.category.border.bottom = '#11111b'
        c.colors.completion.item.selected.fg = '#cdd6f4'
        c.colors.completion.item.selected.bg = '#313244'
        c.colors.completion.item.selected.border.top = '#313244'
        c.colors.completion.item.selected.border.bottom = '#313244'
        c.colors.completion.item.selected.match.fg = '#fab387'
        c.colors.completion.match.fg = '#fab387'
        c.colors.completion.scrollbar.fg = '#6c7086'
        c.colors.completion.scrollbar.bg = '#181825'

        c.colors.statusbar.normal.fg = '#cdd6f4'
        c.colors.statusbar.normal.bg = '#181825'
        c.colors.statusbar.insert.fg = '#1e1e2e'
        c.colors.statusbar.insert.bg = '#fab387'
        c.colors.statusbar.passthrough.fg = '#1e1e2e'
        c.colors.statusbar.passthrough.bg = '#f9e2af'
        c.colors.statusbar.command.fg = '#cdd6f4'
        c.colors.statusbar.command.bg = '#181825'
        c.colors.statusbar.caret.fg = '#1e1e2e'
        c.colors.statusbar.caret.bg = '#cba6f7'
        c.colors.statusbar.caret.selection.fg = '#1e1e2e'
        c.colors.statusbar.caret.selection.bg = '#cba6f7'
        c.colors.statusbar.progress.bg = '#fab387'
        c.colors.statusbar.url.fg = '#cdd6f4'
        c.colors.statusbar.url.success.http.fg = '#a6e3a1'
        c.colors.statusbar.url.success.https.fg = '#a6e3a1'
        c.colors.statusbar.url.error.fg = '#f38ba8'
        c.colors.statusbar.url.warn.fg = '#f9e2af'
        c.colors.statusbar.url.hover.fg = '#89b4fa'

        c.colors.tabs.bar.bg = '#181825'
        c.colors.tabs.odd.fg = '#a6adc8'
        c.colors.tabs.odd.bg = '#1e1e2e'
        c.colors.tabs.even.fg = '#a6adc8'
        c.colors.tabs.even.bg = '#181825'
        c.colors.tabs.selected.odd.fg = '#cdd6f4'
        c.colors.tabs.selected.odd.bg = '#313244'
        c.colors.tabs.selected.even.fg = '#cdd6f4'
        c.colors.tabs.selected.even.bg = '#313244'
        c.colors.tabs.pinned.odd.bg = '#45475a'
        c.colors.tabs.pinned.even.bg = '#45475a'
        c.colors.tabs.pinned.selected.odd.bg = '#313244'
        c.colors.tabs.pinned.selected.even.bg = '#313244'
        c.colors.tabs.indicator.start = '#fab387'
        c.colors.tabs.indicator.stop = '#fab387'
        c.colors.tabs.indicator.error = '#f38ba8'

        c.colors.contextmenu.menu.fg = '#cdd6f4'
        c.colors.contextmenu.menu.bg = '#181825'
        c.colors.contextmenu.selected.fg = '#cdd6f4'
        c.colors.contextmenu.selected.bg = '#313244'
        c.colors.contextmenu.disabled.fg = '#6c7086'

        c.colors.downloads.bar.bg = '#181825'
        c.colors.downloads.start.fg = '#1e1e2e'
        c.colors.downloads.start.bg = '#89dceb'
        c.colors.downloads.stop.fg = '#1e1e2e'
        c.colors.downloads.stop.bg = '#a6e3a1'
        c.colors.downloads.error.fg = '#f38ba8'

        c.colors.messages.info.fg = '#cdd6f4'
        c.colors.messages.info.bg = '#181825'
        c.colors.messages.info.border = '#11111b'
        c.colors.messages.warning.fg = '#1e1e2e'
        c.colors.messages.warning.bg = '#f9e2af'
        c.colors.messages.warning.border = '#11111b'
        c.colors.messages.error.fg = '#1e1e2e'
        c.colors.messages.error.bg = '#f38ba8'
        c.colors.messages.error.border = '#11111b'

        c.colors.prompts.fg = '#cdd6f4'
        c.colors.prompts.bg = '#181825'
        c.colors.prompts.border = '1px solid #11111b'
        c.colors.prompts.selected.fg = '#cdd6f4'
        c.colors.prompts.selected.bg = '#313244'

        c.colors.keyhint.fg = '#cdd6f4'
        c.colors.keyhint.suffix.fg = '#fab387'
        c.colors.keyhint.bg = '#181825'
      '';

      qutebrowserWrapped = pkgs.symlinkJoin {
        name = "qutebrowser";
        paths = [ pkgs.qutebrowser ];
        nativeBuildInputs = [ pkgs.makeWrapper ];
        postBuild = ''
          wrapProgram $out/bin/qutebrowser --add-flags "--config-py ${qutebrowserConfig}"
        '';
      };

      quteAppScript = pkgs.writeShellApplication {
        name = "qute-app";
        text = ''
          # qute-app <name> <url> [extra qutebrowser args...]
          name=$1; url=$2; shift 2
          base="''${XDG_DATA_HOME:-$HOME/.local/share}/qute-app/$name"
          mkdir -p "$base"
          exec ${lib.getExe' qutebrowserWrapped "qutebrowser"} \
            --basedir "$base" \
            --desktop-file-name "qute-$name" \
            -s tabs.show never \
            -s statusbar.show in-mode \
            -s window.title_format '{current_title}' \
            "$@" \
            "$url"
        '';
      };

      quteUserscripts =
        pkgs.runCommand "qutebrowser-catppuccin-gm"
          {
            nativeBuildInputs = [
              pkgs.lessc
              pkgs.python3
            ];
          }
          ''
            mkdir -p $out
            python3 ${./qutebrowser-userstyles.py} \
              ${inputs.catppuccin-mocha-userstyles} \
              ${inputs.catppuccin-userstyles} \
              $out
          '';
    in
    {
      packages.myQutebrowserConfig = qutebrowserConfig;
      packages.myQutebrowser = qutebrowserWrapped;
      packages.quteApp = quteAppScript;
      packages.myQuteUserscripts = quteUserscripts;
    };

  flake.nixosModules.qutebrowser =
    { pkgs, lib, ... }:
    let
      system = pkgs.stdenv.hostPlatform.system;
      myQutebrowser = self.packages.${system}.myQutebrowser;
      quteApp = self.packages.${system}.quteApp;
      myQuteUserscripts = self.packages.${system}.myQuteUserscripts;
    in
    {
      environment.systemPackages = [
        myQutebrowser
        quteApp
      ];

      systemd.user.tmpfiles.rules = [
        "L+ %h/.local/share/qutebrowser/greasemonkey/catppuccin - - - - ${myQuteUserscripts}"
      ];

      xdg.mime.defaultApplications = {
        "text/html" = "org.qutebrowser.qutebrowser.desktop";
        "x-scheme-handler/http" = "org.qutebrowser.qutebrowser.desktop";
        "x-scheme-handler/https" = "org.qutebrowser.qutebrowser.desktop";
        "x-scheme-handler/about" = "org.qutebrowser.qutebrowser.desktop";
        "x-scheme-handler/unknown" = "org.qutebrowser.qutebrowser.desktop";
      };
    };
}
