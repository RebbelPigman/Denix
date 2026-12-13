{ self, inputs, ... }: {
  perSystem =
    { pkgs, lib, ... }:
    let
      c = self.lib.theme.colors;
      f = self.lib.theme.fonts;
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
        c.colors.hints.bg = '${c.mauve}'
        c.colors.hints.fg = '${c.base}'
        c.colors.hints.match.fg = '#63547e'   # 60 % base over mauve (Vimium opacity 0.6)
        c.hints.border = '1px solid ${c.base}'
        c.hints.radius = 3
        c.fonts.hints = 'bold 10pt ${f.mono}'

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
        c.fonts.default_family = '${f.mono}'
        c.downloads.location.directory = '~/Downloads'

        # --- Tabs: vertical, left side, icons only (no title text)
        c.tabs.position = 'left'
        c.tabs.width = 44
        c.tabs.title.format = ""
        c.tabs.title.format_pinned = ""
        c.tabs.favicons.show = 'always'
        c.tabs.padding = {'top': 4, 'bottom': 4, 'left': 4, 'right': 4}

        # --- UI theme: Catppuccin Mocha (self.lib.theme)
        c.colors.completion.fg = '${c.text}'
        c.colors.completion.odd.bg = '${c.base}'
        c.colors.completion.even.bg = '${c.mantle}'
        c.colors.completion.category.fg = '${c.mauve}'
        c.colors.completion.category.bg = '${c.mantle}'
        c.colors.completion.category.border.top = '${c.crust}'
        c.colors.completion.category.border.bottom = '${c.crust}'
        c.colors.completion.item.selected.fg = '${c.text}'
        c.colors.completion.item.selected.bg = '${c.surface0}'
        c.colors.completion.item.selected.border.top = '${c.surface0}'
        c.colors.completion.item.selected.border.bottom = '${c.surface0}'
        c.colors.completion.item.selected.match.fg = '${c.peach}'
        c.colors.completion.match.fg = '${c.peach}'
        c.colors.completion.scrollbar.fg = '${c.overlay0}'
        c.colors.completion.scrollbar.bg = '${c.mantle}'

        c.colors.statusbar.normal.fg = '${c.text}'
        c.colors.statusbar.normal.bg = '${c.mantle}'
        c.colors.statusbar.insert.fg = '${c.base}'
        c.colors.statusbar.insert.bg = '${c.peach}'
        c.colors.statusbar.passthrough.fg = '${c.base}'
        c.colors.statusbar.passthrough.bg = '${c.yellow}'
        c.colors.statusbar.command.fg = '${c.text}'
        c.colors.statusbar.command.bg = '${c.mantle}'
        c.colors.statusbar.caret.fg = '${c.base}'
        c.colors.statusbar.caret.bg = '${c.mauve}'
        c.colors.statusbar.caret.selection.fg = '${c.base}'
        c.colors.statusbar.caret.selection.bg = '${c.mauve}'
        c.colors.statusbar.progress.bg = '${c.peach}'
        c.colors.statusbar.url.fg = '${c.text}'
        c.colors.statusbar.url.success.http.fg = '${c.green}'
        c.colors.statusbar.url.success.https.fg = '${c.green}'
        c.colors.statusbar.url.error.fg = '${c.red}'
        c.colors.statusbar.url.warn.fg = '${c.yellow}'
        c.colors.statusbar.url.hover.fg = '${c.blue}'

        c.colors.tabs.bar.bg = '${c.mantle}'
        c.colors.tabs.odd.fg = '${c.subtext0}'
        c.colors.tabs.odd.bg = '${c.base}'
        c.colors.tabs.even.fg = '${c.subtext0}'
        c.colors.tabs.even.bg = '${c.mantle}'
        c.colors.tabs.selected.odd.fg = '${c.text}'
        c.colors.tabs.selected.odd.bg = '${c.surface0}'
        c.colors.tabs.selected.even.fg = '${c.text}'
        c.colors.tabs.selected.even.bg = '${c.surface0}'
        c.colors.tabs.pinned.odd.bg = '${c.surface1}'
        c.colors.tabs.pinned.even.bg = '${c.surface1}'
        c.colors.tabs.pinned.selected.odd.bg = '${c.surface0}'
        c.colors.tabs.pinned.selected.even.bg = '${c.surface0}'
        c.colors.tabs.indicator.start = '${c.peach}'
        c.colors.tabs.indicator.stop = '${c.peach}'
        c.colors.tabs.indicator.error = '${c.red}'

        c.colors.contextmenu.menu.fg = '${c.text}'
        c.colors.contextmenu.menu.bg = '${c.mantle}'
        c.colors.contextmenu.selected.fg = '${c.text}'
        c.colors.contextmenu.selected.bg = '${c.surface0}'
        c.colors.contextmenu.disabled.fg = '${c.overlay0}'

        c.colors.downloads.bar.bg = '${c.mantle}'
        c.colors.downloads.start.fg = '${c.base}'
        c.colors.downloads.start.bg = '${c.sky}'
        c.colors.downloads.stop.fg = '${c.base}'
        c.colors.downloads.stop.bg = '${c.green}'
        c.colors.downloads.error.fg = '${c.red}'

        c.colors.messages.info.fg = '${c.text}'
        c.colors.messages.info.bg = '${c.mantle}'
        c.colors.messages.info.border = '${c.crust}'
        c.colors.messages.warning.fg = '${c.base}'
        c.colors.messages.warning.bg = '${c.yellow}'
        c.colors.messages.warning.border = '${c.crust}'
        c.colors.messages.error.fg = '${c.base}'
        c.colors.messages.error.bg = '${c.red}'
        c.colors.messages.error.border = '${c.crust}'

        c.colors.prompts.fg = '${c.text}'
        c.colors.prompts.bg = '${c.mantle}'
        c.colors.prompts.border = '1px solid ${c.crust}'
        c.colors.prompts.selected.fg = '${c.text}'
        c.colors.prompts.selected.bg = '${c.surface0}'

        c.colors.keyhint.fg = '${c.text}'
        c.colors.keyhint.suffix.fg = '${c.peach}'
        c.colors.keyhint.bg = '${c.mantle}'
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
