# Denix

NixOS multi-host flake using [flake-parts](https://github.com/hercules-ci/flake-parts) and [import-tree](https://github.com/vic/import-tree). Shared features live as named `nixosModules.*` / `homeModules.*`. Each machine opts in by importing those names from its host files.

Repo: [github.com/RebbelPigman/Denix](https://github.com/RebbelPigman/Denix)

This file is a map of the tree and how to turn pieces on. It is not a description of a running machine.

---

## How the flake is wired

`flake.nix` only declares inputs and hands every file under `modules/` to flake-parts:

```nix
outputs = inputs: inputs.flake-parts.lib.mkFlake { inherit inputs; } (inputs.import-tree ./modules);
```

`modules/parts.nix` sets the systems list and imports Home Manager's flake module.

Every other `.nix` file under `modules/` is itself a flake-parts module. It typically writes into:

| Attrset | Purpose |
| --- | --- |
| `flake.nixosConfigurations.<Host>` | Buildable NixOS system (`nixos-rebuild --flake .#Host`) |
| `flake.nixosModules.<name>` | Shared system feature, imported by a host configuration |
| `flake.homeModules.<name>` | Shared Home Manager feature, imported by a host home module |
| `flake.homeConfigurations.<name>` | Standalone HM config (optional; used for `home-manager --flake`) |
| `perSystem.packages.<name>` | Wrapped packages (`myNiri`, `myNoctalia`) and baked sway files (`mySwayConfig`, `myWaybar`) |

`import-tree` loads **git-tracked** files. A new module that is not `git add`ed does not exist as `self.nixosModules.*` / `self.homeModules.*` and evaluation fails with a missing attribute.

Host `default.nix` files call `nixosSystem` with no `specialArgs`. NixOS modules reach `self` / `inputs` by closing over the flake-parts arguments, not as module arguments. Home modules get `inputs` from `myHomeManager`'s `extraSpecialArgs`.

### Package channels

| Input | Role |
| --- | --- |
| `nixpkgs` (`nixos-unstable`) | NixOS + every package set (system, Home Manager, wrappers) |
| `home-manager` (`master`) | Module API + packages follow `nixpkgs` |
| `wrapper-modules` | niri + noctalia-shell wrappers |
| `plasma-manager` | Plasma rice (`homeModules.plasma` / `homeModules.karousel`) |
| `hermes-agent` | Hermes Agent HM module + package (denix-rebuild overrides to upstream HEAD). Does not follow `nixpkgs`, so the cachix hits match |
| `grok-bot` | Grok Bot desktop agent (`jordangarrison/grok-bot-flake`) |
| `catppuccin-mocha-userstyles` | Rebb's Stylus UserCSS source for qutebrowser Greasemonkey page themes (`flake = false`) |
| `catppuccin-userstyles` | `catppuccin/userstyles` — pinned LESS lib those UserCSS files import (`flake = false`) |

---

## Layout

```
flake.nix
modules/
  parts.nix                          # flake-parts systems + HM flake module
  features/
    system-programs/                 # flake.nixosModules.*  (+ perSystem wrappers) — configured programs
      atuin.nix                      # nixosModules.atuin — theme
      bat.nix                        # nixosModules.bat — theme
      btop.nix                       # nixosModules.btop — hiPrio wrap + theme
      fastfetch.nix                  # nixosModules.fastfetch — modules/theme config.jsonc
      fuzzel.nix
      fzf.nix                        # nixosModules.fzf — FZF_DEFAULT_OPTS colors
      kitty.nix                      # nixosModules.kitty — system kitty.conf, TERMINAL
      niri.nix                       # nixosModules.niri + packages.myNiri
      noctalia.json                  # settings baked into myNoctalia
      noctalia.nix                   # packages.myNoctalia (not a nixosModule)
      qutebrowser.nix                # packages.myQutebrowser / quteApp / myQuteUserscripts
      qutebrowser-userstyles.py      # Stylus UserCSS -> qutebrowser Greasemonkey converter (not a module)
      sway.nix                       # nixosModules.sway + packages.mySwayConfig / myWaybar, swaylock hiPrio wrap + theme
      waydroid.nix                   # nixosModules.waydroid — not imported by any host
      yazi.nix                       # nixosModules.yazi — flavors + openers, imv/mpv/vim conf + MIME + EDITOR/VISUAL
      zellij.nix                     # nixosModules.zellij — theme, ZELLIJ_CONFIG_DIR
    system-setups/                   # flake.nixosModules.*  (+ perSystem wrappers) — host stacks, display, timers
      core.nix                       # floor: ly, fonts, nix, keyring. imports the program files
      denix-weekly-switch.nix        # Sunday 20:00 switch, every core host (+ denix-gc)
      desk.nix
      game.nix
      hermes-rebuild.nix             # nixosModules.hermesRebuild — denix-rebuild (Unison)
      home-manager.nix               # flake.nixosModules.myHomeManager
      karousel.nix                   # nixosModules.karousel (packages only)
      lan-ssh.nix                    # nixosModules.lanSsh (Unison + Aurelius + Acetus)
      office.nix                     # imports plasma
      plasma.nix                     # nixosModules.plasma + homeModules.plasma
      tiny.nix                       # nixosModules.tiny — old X+i3 core, not imported
      windows.nix                    # VirtualBox + Windows 11 Pro VM
    user/                            # flake.homeModules.*
      catfish.nix                    # fish + kitty
      tela.nix                       # GTK/Qt Tela-circle for niri hosts
      hermes.nix                     # Hermes Agent (imports agents; limp timers)
      denix-host/SKILL.md            # Hermes skill, copied into ~/Hermes/skills by hermes
      hermes-catppuccin/             # Hermes skin + dashboard theme, copied by hermes
      agents.nix                     # Grok Bot + Claude Code + Antigravity CLI. imports cursor
      cursor.nix                     # Cursor IDE (pkgs.code-cursor)
      jupyter.nix                    # JupyterLab + qute-app desktop entry
      quarto.nix                     # Quarto publishing CLI (pkgs.quarto)
      karousel.nix                   # Karousel shortcuts / kwinrc
      lan-ssh-client.nix             # homeModules.lanSshClient + hermesRemoteWebui
  hosts/
    Default/   Aurelius/   Unison/   Acetus/
      default.nix                    # nixosConfigurations.<Host>
      configuration.nix              # nixosModules.*Configuration  ← activate system features here
      hardware-configuration.nix     # nixosModules.*Hardware
      home.nix                       # homeModules + optional homeConfigurations  ← activate user features here
```

Convention for a host named `Aurelius`:

| File | Exports |
| --- | --- |
| `default.nix` | `nixosConfigurations.Aurelius` → imports `nixosModules.aureliusConfiguration` |
| `configuration.nix` | `nixosModules.aureliusConfiguration` |
| `hardware-configuration.nix` | `nixosModules.aureliusHardware` |
| `home.nix` | `homeModules.aureliusHome` and `homeConfigurations.rebbAurelius` |

Unison uses `unisonHome` / `rebbUnison`. Default uses `johnModule` / `john`. Home module names stay unique per host so two `rebb` homes do not collide.

---

## Where to activate modules

Nothing in `features/` turns itself on for a machine. You attach it in the host files.

### 1. System features — `hosts/<Host>/configuration.nix`

Add the feature to `imports` on `nixosModules.<host>Configuration`:

```nix
imports = [
  self.nixosModules.aureliusHardware # that host's hardware module
  self.nixosModules.myHomeManager   # required if the host has HM users
  self.nixosModules.desk            # pulls core (and core's sway) — do not also import core
  self.nixosModules.niri
  # self.nixosModules.sway         # already imported by core via desk — never import it again
  self.nixosModules.game
  # self.nixosModules.office        # pulls plasma + karousel + LO/TeX/…
];
```

A host that does not import `desk` (Default, Acetus) still imports `self.nixosModules.core` directly as the baseline.

Then wire the user:

```nix
home-manager.users.rebb = self.homeModules.aureliusHome;
```

Host-only NixOS options (bootloader, hostname, users, linger, pipewire, bluetooth) stay in this same file. Do not copy shared package lists here — import the feature module instead.

### 2. User features — `hosts/<Host>/home.nix`

Add the feature to `imports` on that host's `homeModules.*`:

```nix
flake.homeModules.aureliusHome = { ... }: {
  imports = [
    self.homeModules.catfish
    self.homeModules.tela
    self.homeModules.jupyter
  ];
  # host-only packages / overlays below
};
```

Do **not** attach `tela` or `hermes` via `home-manager.sharedModules`. Those options (`gtk.iconTheme.package`, unique service units) are not merge-safe if imported twice.

### 3. Plasma rice — pulled by `office` / `plasma`, not by niri hosts

`nixosModules.plasma` already sets:

```nix
home-manager.sharedModules = [
  self.homeModules.plasma
  self.homeModules.karousel
];
```

So a host that imports `office` or `plasma` gets the rice for every HM user on that host. Niri hosts (Aurelius) must **not** import `plasma`, `karousel`, or `office`. Unison imports `office`.

`sharedModules` only exist under the NixOS Home Manager integration. Standalone `home-manager switch --flake .#rebbUnison` does not get the plasma / karousel rice.

### 4. Wrappers and baked config — not imported as modules

`packages.myNiri` and `packages.myNoctalia` are `perSystem` wrappers. `nixosModules.niri` points `programs.niri.package` at `myNiri`. `myNiri` starts `myNoctalia` at login.

Sway is not wrapped. `packages.mySwayConfig` is a baked config file; `nixosModules.sway` passes it with `programs.sway.extraOptions = [ "--config" … ]`. `packages.myWaybar` is the waybar config + style dir that config execs. Edit:

- niri binds / outputs / window rules → `modules/features/system-programs/niri.nix`
- sway binds / outputs / window rules / waybar / mako → `modules/features/system-programs/sway.nix`
- noctalia bar / theme JSON → `modules/features/system-programs/noctalia.json`

### 5. Hardware — `hosts/<Host>/hardware-configuration.nix`

Generated-style filesystem / initrd / CPU bits live here as `nixosModules.<host>Hardware`. The host configuration imports that name. Default's hardware file is a stub: it only sets `nixpkgs.hostPlatform`.

---

## What each module does

### System — `modules/features/system-programs/` + `modules/features/system-setups/`

#### `core` → `nixosModules.core`

Baseline that every host gets. A host that imports `desk` gets `core` through it; import `core` directly only on a host that does not import `desk` (Default, Acetus). This is the floor — it does not own any program's configuration. It imports the program files below; a host that imports `core` (directly or through `desk`) must not import those program modules again.

- ly display manager (no X11), gnome-keyring, sway import (do not import `sway` again on a host)
- NetworkManager, polkit, `allowUnfree`
- flakes + nix-command
- Hermes Agent cachix substituter (`https://hermes-agent.cachix.org`)
- BlexMono Nerd Font + Sarasa Gothic, fontconfig defaults
- bare packages with no configuration of their own: git, wget, lynx, eza, dust, tldr, atop, htop, powertop, brightnessctl

The first rebuild that needs the Hermes cache must pass the same `--option extra-substituters` / `--option extra-trusted-public-keys` flags. `nix.settings` only apply after a successful switch.

#### `qutebrowser` → `nixosModules.qutebrowser` + `perSystem.packages.myQutebrowser` / `quteApp` / `myQuteUserscripts`

- qutebrowser is wrapped (`packages.myQutebrowser`) with `--config-py` baking in Catppuccin Mocha UI colors and a Vimium-whitelist keymap (`packages.myQutebrowserConfig`). `packages.quteApp` is the web-app runner (`qute-app <name> <url>`): per-app `--basedir`, its own `--desktop-file-name qute-<name>` app_id, chromeless tabs/statusbar. Page-theme Greasemonkey scripts come from `packages.myQuteUserscripts` (see `qutebrowser-userstyles.py` below) via a `systemd.user.tmpfiles.rules` link into `~/.local/share/qutebrowser/greasemonkey/catppuccin`.
- `qutebrowser-userstyles.py` converts `catppuccin-mocha-userstyles` (Rebb's Stylus UserCSS repo) into qutebrowser Greasemonkey userscripts: resolves the pinned `catppuccin-userstyles` LESS lib, compiles with `lessc`, splits each `@-moz-document` block into its own runtime-matched `<style>` injection. `discord-catppuccin-mocha.user.css` and `stylus-catppuccin-mocha.user.css` are skipped (remote non-lib import / Stylus UI only).
- web MIME defaults (`text/html`, `http`/`https`/`about`/`unknown` scheme handlers) live here

#### `kitty` → `nixosModules.kitty`

- system conf `environment.etc."xdg/kitty/kitty.conf"` (`lib.mkDefault`): Catppuccin-Mocha include, then `tab_bar_background none`, no `shell` line
- catfish's `~/.config/kitty/kitty.conf` overrides it, including `shell fish`
- `TERMINAL=kitty`

#### `bat` → `nixosModules.bat`

- Catppuccin Mocha theme (`programs.bat.settings.theme`, theme file under `/etc/bat/themes`)

#### `atuin` → `nixosModules.atuin`

- Catppuccin Mocha Mauve theme (`programs.atuin.settings.theme.name`, theme file under `/etc/atuin/themes`)

#### `btop` → `nixosModules.btop`

- `hiPrio` wrapper script that injects `--config` / `--themes-dir` pointing at a Catppuccin Mocha theme and conf, since btop does not read `XDG_CONFIG_DIRS`

#### `zellij` → `nixosModules.zellij`

- Catppuccin Mocha theme in `/etc/zellij/config.kdl`
- `ZELLIJ_CONFIG_DIR=/etc/zellij`

#### `fastfetch` → `nixosModules.fastfetch`

- Catppuccin Mocha (mauve keys, blue title/logo) `/etc/fastfetch/config.jsonc`, including the `modules` list fastfetch 2.68+ requires

#### `fzf` → `nixosModules.fzf`

- Catppuccin Mocha `FZF_DEFAULT_OPTS` colors

#### `yazi` → `nixosModules.yazi`

- Catppuccin Mocha flavor (`programs.yazi.flavors`, `yazi-rs/flavors`)
- openers: `edit` → vim, `open` → qutebrowser (new window), `play` → mpv
- vim: Catppuccin Mocha colorscheme on `vim-full.customize`, text MIME defaults (`text/plain`, `text/*`, json/shellscript/xml/yaml/toml) → `vim.desktop`, `EDITOR=vim`, `VISUAL=vim`
- mpv: Catppuccin Mocha OSD/background colors in `/etc/mpv/mpv.conf`, audio/video MIME defaults → `mpv.desktop`
- imv: Catppuccin Mocha background in `/etc/imv_config`, image MIME defaults → `imv.desktop`

#### `desk` → `nixosModules.desk`

DE-agnostic GUI layer. Import on desktop hosts (niri, sway, or plasma). Imports `core` (and therefore `sway`). A host that imports `desk` must not also import `core` directly.

- gvfs
- MIME: directories → Nautilus, text → Kate (`mkForce` over yazi.nix's vim conf), PDF/epub → zathura, torrents → qBittorrent
- `nautilus`
- kate, kalk, kolourpaint, qt6ct, qalculate-gtk, adw-gtk3, nwg-look, zathura, rmpc, vlc, qbittorrent, pavucontrol, wl-clipboard, wayland-utils, xdg-utils, ffmpeg, zip/unzip/p7zip/unrar
- anki, obsidian, dropbox, brave, google-chrome (qutebrowser comes from `qutebrowser.nix`, which core imports, not desk)

#### `game` → `nixosModules.game`

- Steam (`remotePlay` and LAN transfer firewall open, dedicated server closed), `extraCompatPackages = [ proton-ge-bin ]`
- gamescope + gamemode
- Heroic overridden with gamescope + gamemode on its extraPkgs
- vesktop, plus a hiPrio `vesktop.desktop` with `Name=Discord` so fuzzel finds it. Exec stays `vesktop`. prismlauncher
- `services.pipewire.alsa.support32Bit` for Steam. Hosts still enable pipewire.
- Waydroid is `nixosModules.waydroid`, not this module. Import only on a host that has images; no host imports it now.

After the first switch that includes `waydroid`, as root:

```bash
sudo waydroid init -s GAPPS
sudo systemctl start waydroid-container
waydroid session start
waydroid show-full-ui
```

Play Protect then needs the container's Android ID registered. ARM-only Play games need `libhoudini` / `libndk` via waydroid-script (not packaged here). Waydroid needs Wayland (niri / sway). NVIDIA / some RX 6800 parts fall back to SwiftShader in `/var/lib/waydroid/waydroid_base.prop`. `nixosModules.waydroid` already sets `virtualisation.waydroid.package = pkgs.waydroid-nftables` (`linuxPackages_latest` often has no `ip_tables`) and `net.ipv4.ip_forward = 1`. It does not turn on `networking.nftables`.

#### `myHomeManager` → `nixosModules.myHomeManager` (`home-manager.nix`)

Turns Home Manager on for the NixOS system.

- `useGlobalPkgs = true` — HM uses the NixOS `pkgs` (core's `allowUnfree` applies)
- `useUserPackages = true`
- `backupFileExtension = "backup"`, `overwriteBackup = true`
- forwards `inputs` via `extraSpecialArgs`

Does not assign users. The host configuration sets `home-manager.users.<name> = self.homeModules.<thatHome>`.

Standalone `homeConfigurations.*` build their own `import inputs.nixpkgs { allowUnfree = true; }` (john's does not set `allowUnfree`).

#### `niri` → `nixosModules.niri` + `packages.myNiri`

- `programs.niri.enable`, package = wrapped `myNiri`
- system `tela-circle-icon-theme`

Wrapper settings (in the same file):

- toolkit env: `QT_SCALE_FACTOR=1`, `GDK_SCALE=1`, `GTK_THEME=adw-gtk3-dark`, `GTK_ICON_THEME=Tela-circle-dark`, qt6ct
- outputs `eDP-1` / `HDMI-A-1` / `HDMI-A-2` / `DP-1` / `DP-2` / `DP-3` scale `1.0` (unknown connectors are ignored)
- spawn-at-startup: `myNoctalia`, `dropbox`. xwayland-satellite
- US kbd with caps↔escape, ralt compose, mac numpad; touchpad tap + natural scroll
- Catppuccin-ish layout colors, named workspaces `Browser` / `Desk` / `Drawr`
- window rules (floating kitty, browsers + qutebrowser on Browser, Obsidian/qute-app instances on Desk, kitty-drawr / Steam / Vesktop / grok-bot on Drawr)
- keybinds (kitty, Drawr kitty, fuzzel, noctalia IPC, browsers incl. `Mod+F5` qutebrowser, yazi/nautilus, F-keys incl. `Mod+F4` grok-bot, `Mod+F9` obsidian, `Mod+F10` cursor, `Mod+F11` quarto (held kitty), volume/brightness)

Do not also put `homeModules.tela` on `home-manager.sharedModules`.

#### `sway` → `nixosModules.sway` + `packages.mySwayConfig` / `packages.myWaybar`

Lean Wayland session. `core` imports this. Do not import it again from a host. Every host therefore lists sway in ly next to its main session. Does not start Noctalia.

- `programs.sway.enable` with the stock package, `extraOptions = [ "--config" mySwayConfig ]`, `wrapperFeatures.gtk`
- extraPackages (replaces the nixpkgs default foot/wmenu/pulseaudio set): slurp, grim, waybar, mako
- system `tela-circle-icon-theme`
- branches on `services.desktopManager.plasma6.enable`:
  - **plasma off** (Aurelius): `extraSessionCommands` pin qt6ct, `adw-gtk3-dark`, `Tela-circle`, scale 1. Portals `wlr` + `gtk`
  - **plasma on** (Unison): `QT_QPA_PLATFORMTHEME=kde`, `GTK_THEME=Breeze`, breeze cursors 48. Portals kde by default; wlr for ScreenCast / Screenshot / RemoteDesktop / InputCapture; gtk for Notification / Wallpaper / GlobalShortcuts; kwallet for Secret. `gnome-keyring` is forced off and `gcr-ssh-agent` on, `kwallet-pam` units, and `/etc/sway/config.d/plasma.conf` execs a hook (ksecretd, kded6, polkit-kde agent, `pam_kwallet_init`, wallpaper from `~/.wallpaper`)
- `xdg.portal.config.sway` is `mkForce`

Baked config (`packages.mySwayConfig`):

- include `/etc/sway/config.d/*` so NixOS session bits still apply
- outputs `eDP-1` / `HDMI-A-1` / `HDMI-A-2` / `DP-1` / `DP-2` / `DP-3` scale `1`, solid `#181825` background
- US kbd with caps↔escape, ralt compose, mac numpad; touchpad tap + natural scroll
- Catppuccin-ish colors, named workspaces `Browse` / `Desk` / `Drawr` (Browse and Desk tabbed)
- window assigns + floating kitty/nautilus/qalculate/anki (60×80 % centred), mpv, imv. qutebrowser assigns to Browse; qute-app instances (`^qute-`) assign to Desk
- keybinds: kitty, Drawr kitty, fuzzel (baked ini), browsers incl. `$mod+Alt+b` qutebrowser, nautilus, obsidian, workspace / move chords on `Mod+Alt` / `Mod+Ctrl+Alt` + h/j/k, volume / brightness via `wpctl` / `brightnessctl`, `Print` → grim + slurp to `~/Pictures`
- F-keys are not niri's: `F2`, `F5`–`F8` open Hermes on Drawr (`hermes`, Denix chat, `-p programmer`, `-p obsidian`, plain chat), `F1` python, `F3` yazi, `F10`–`F12` htop / atop / btop
- waybar (`packages.myWaybar`, right side), mako with forced timeouts, a lid-switch inhibitor (sway only), and a session script that starts `dropbox` and `grok-bot` if they are on PATH. No swayidle

Also in this module: a `hiPrio` wrapper script for `swaylock` that injects `--config` pointing at a Catppuccin Mocha swaylock config, since swaylock does not read `/etc`.

Do not import `office` / `plasma` / `karousel` on a sway-only host. Do not also put `homeModules.tela` on `home-manager.sharedModules`. Hosts that use sway still enable pipewire + `power-profiles-daemon` + `upower` in the host configuration (volume binds use `wpctl`).

#### `noctalia` → `packages.myNoctalia` only

Not a NixOS module. Wraps `noctalia-shell` with `modules/features/system-programs/noctalia.json` (`settings.bar`, wallpaper, launcher, control center, …). `myNiri` launches it. Hosts that use niri still enable bluetooth + `power-profiles-daemon` + `upower` in the host configuration so the bar's widgets have backends.

#### `plasma` → `nixosModules.plasma` + `homeModules.plasma`

NixOS side:

- imports `desk` + `karousel`; `desk` pulls `core`
- Plasma 6, kdeconnect
- filelight, partitionmanager, ksystemlog, kcharselect, isoimagewriter
- Tela-circle, Catppuccin KDE mocha/mauve
- `home-manager.sharedModules` = plasma + karousel home modules

Home side (`homeModules.plasma`):

- plasma-manager rice: Scratchy + CatppuccinMochaMauve + Tela-circle-purple-dark + Breeze widgets (kde platform theme, not qtct)
- `GTK_THEME=Breeze` (session var + dconf) and an activation fix for blank `gtk-theme-name` written by kde-gtk-config
- BlexMono fonts, four virtual desktops, focus-follows-mouse, shortcuts, kwinrules opacity for konsole/dolphin/okular/anki/kitty/obsidian
- wallpaper path `~/.wallpaper`

Office/plasma hosts only (Unison). Keep off Aurelius.

#### `karousel` → `nixosModules.karousel` (packages) + `homeModules.karousel` (rice)

System: `kdePackages.karousel` + `kwin-script-geometry-change`.

Home: enables the plugins, gaps, preset widths, windowRules (plasmashell/krunner/kitty/steam floating, etc.), and the full Karousel shortcut map.

Imported automatically by `nixosModules.plasma`. Do not import the home module on a niri host.

#### `office` → `nixosModules.office`

Imports `plasma` (and therefore desk + core + sway + karousel + plasma rice). Adds LibreOffice-qt6, hunspell en-GB/en-US, pdfarranger, texstudio, texliveMedium, ghostscript, poppler-utils, krita, gimp, kdenlive.

Use this for a Plasma workstation. Do not combine with `niri` on the same host unless you intentionally want both sessions in ly. Unison's chain is office → plasma → desk → core → sway.

#### `lanSsh` → `nixosModules.lanSsh`

Unison <-> Aurelius SSH over the LAN. No private keys in this repo. The home half (`homeModules.lanSshClient` / `hermesRemoteWebui`) is in `user/lan-ssh-client.nix`; see below.

- `services.openssh` (key-only)
- Avahi mDNS so they resolve as `Unison.local` / `Aurelius.local`
- `rebb` authorized keys: Unison `id_ed25519_lan` (`rebb@lan`) and Aurelius `id_ed25519_lan` (`rebb@lan-aurelius`)

Also grants `rebb` NOPASSWD for `/run/current-system/sw/bin/nixos-rebuild`, `/run/current-system/sw/bin/denix-gc` and `nix-collect-garbage --delete-older-than 30d`, so a rebuild or GC over SSH runs unattended. `denix-gc` itself ships from `denixWeeklySwitch` (in `core`).

#### `hermesRebuild` → `nixosModules.hermesRebuild`

Passwordless rebuild for the Hermes agent (no TTY / askpass). Import on a host that runs `homeModules.hermes` (Unison).

- `denix-rebuild {test|boot|switch}`: root via sudo, only for `SUDO_USER=rebb`. Maps hostname → attr (`default` → `Default`)
- builds as `rebb` with `--override-input hermes-agent github:NousResearch/hermes-agent`, so each run evaluates Hermes upstream HEAD
- boot / switch set the system profile, then `switch-to-configuration <action>` runs under `systemd-run`
- sudo NOPASSWD for `rebb`: `nixos-rebuild`, `denix-rebuild`
- never pass `--sudo` to `nixos-rebuild`; outer sudo is enough

#### `denixWeeklySwitch` → `nixosModules.denixWeeklySwitch`

Sunday 20:00 (host TZ, SAST) `nixos-rebuild switch` of this host, then `denix-gc`. Imported by `core`, so every host runs its own timer. No SSH to other hosts.

- git pull --ff-only as the checkout owner; a failed pull logs and switches the checkout as it is
- switch this host (hostname `default` → attr `Default`), then delete boot entries and store paths older than 30 days
- no Denix checkout at `/home/rebb/Dropbox/Projects/Denix` → log and exit 0
- no `nix flake update`
- plain `nixos-rebuild`: Hermes comes from the locked `hermes-agent`, not upstream HEAD
- timer is `Persistent = true`: a missed Sunday runs at the next boot
- ships `denix-gc`: root only. `nix-collect-garbage --delete-older-than 30d`, then `switch-to-configuration boot` on the current system profile to prune boot entries. sudo NOPASSWD rule for it stays in `lanSsh`

Hermes cron cannot run this (3-minute interrupt).

#### `windows` → `nixosModules.windows`

VirtualBox host and a Windows 11 Pro VM definition. Import on the host that should run it (Aurelius).

- `virtualisation.virtualbox.host.enable` and `enableExtensionPack` (Oracle Extension Pack, PUEL, unfree). USB 2/3 passthrough needs the pack. TPM 2.0 and EFI are in the base package.
- `rebb` in `vboxusers` (`denix.windows.user`).
- `kvm.enable_virt_at_load=0`. nixpkgs only sets that param for kernels >= 6.12 and < 6.16. Kernels 6.16+ still default it to Y, which holds VT-x and blocks VirtualBox. Needs a reboot of that host before the guest can start.
- State dir `/var/lib/denix-windows` (mode 700, owned by `rebb`). Not in git.
- `denix-windows-vm ensure` registers `Windows11Pro`: EFI, TPM 2.0, Secure Boot, 4 CPU, 8192 MB, 100 GiB dynamic disk, NAT, pulse. A boot oneshot runs `ensure`.
- ISO path `denix.windows.iso` (default `/var/lib/denix-windows/Win11.iso`). Not fetched.
- Product key is the host OEM `MSDM` table, copied to `/var/lib/denix-windows/MSDM.bin` (mode 600) and passed as VirtualBox `CustomTable0`. A `/var/lib/denix-windows/product-key` file is only the fallback. Never printed. Never this repo.
- `denix-windows-vm install` picks the Windows 11 Pro image index, reads that key file, writes a guest password to `/var/lib/denix-windows/password`, and starts an unattended install. Refuses to run twice (`install-started` stamp).
- Guest defaults: 8192 MB RAM, 4 CPUs, 102400 MB disk. Aurelius has 14 GB RAM, so the 8 GB guest leaves little for the host.

---

### User — `modules/features/user/`

#### `catfish` → `homeModules.catfish`

Shared fish + kitty.

- fish aliases: `ff`, `yz`, `vi`/`vim` → nvim
- `home.packages` includes `neovim` and `visidata`. `~/.visidatarc` is Catppuccin Mocha (256-color theme `catppuccin-mocha`). Activation clones or fast-forwards https://github.com/RebbelPigman/nvim into `~/.config/nvim`. A different checkout is left alone.
- abbrs: `nixos-test`, `nixos-switch` (`sudo -n … nixos-rebuild --flake ~/Dropbox/Projects/Denix`, no `#attr`: hostname must equal the attr), `git-acp`, and Hermes launchers `nixos`, `program`, `obsidian-hermes`, `hermes` (→ `hermes chat`). The Hermes abbrs ship to every host that imports catfish, including hosts without Hermes
- kitty: `core` ships `/etc/xdg/kitty/kitty.conf` (Catppuccin-Mocha include, then `tab_bar_background none`, no shell fish); catfish's `~/.config/kitty/kitty.conf` (`themeFile = Catppuccin-Mocha`, tall layout, split/tab maps) overrides it, including shell fish
- Login/SSH shell is not this module — set `users.users.rebb.shell = pkgs.fish` on the host (Unison does; Aurelius keeps bash)

Host homes import this and add host-only bits below the import (both hosts: a `github.com` SSH matchBlock).

#### `tela` → `homeModules.tela`

GTK + Qt icon theme for **niri** hosts.

- `gtk.theme` = adw-gtk3-dark, `gtk.iconTheme` = Tela-circle-dark from `tela-circle-icon-theme`
- qtct platform theme, Fusion. Activation copies one baked conf over both `qt6ct.conf` and `qt5ct.conf` **on every activation** (Fusion + custom palette → noctalia's `qt6ct/colors/noctalia.conf` + Tela-circle-dark). The files stay writable, but anything applied in the qt6ct GUI is reset by the next activation. Do not HM-manage the color file — noctalia's qt template writes it.
- `GTK_ICON_THEME=Tela-circle-dark`, `GTK_THEME=adw-gtk3-dark`, `QT_QPA_PLATFORMTHEME=qt6ct` (mkForce)

Import **once** from the host home module (`aureliusHome`). Unique option — a second attach fails the rebuild.

#### `hermes` → `homeModules.hermes`

Hermes Agent + xAI proxy + agents (Grok Bot, Claude Code).

- `programs.hermes-agent` / `services.hermes-agent` (gateway, `xai-oauth`, default model `grok-4.7`, `gateway.multiplex_profiles`)
- `extraPackages = [ pkgs.systemd ]` so the gateway unit PATH has `systemd-run`. Cron workers need it for `systemd-run --user --scope`. Without it dispatch stays degraded and a gateway restart kills the job.
- settings also pin: Catppuccin Mocha CLI skin + dashboard theme, `updates.check = false`, plugin `hermes-session-reset-policy` (local, patched — do not `hermes plugins update`), `terminal.cwd = "."`, and `approvals.mode = smart` with a policy that mirrors the rebuild phrase gates
- `hermesHomeFiles`: `skills/denix-host/SKILL.md` and the two `hermes-catppuccin/*.yaml` files. Activation also copies the skin and theme into every `~/Hermes/profiles/*`
- API server on `127.0.0.1:8642` (needs `API_SERVER_KEY` in `~/Hermes/secrets.env`)
- `hermes-proxy` on `:8645`
- Hermes Web Dashboard unit on `:9119` (`hermes dashboard --no-open`)
- `qute-app` desktop entry `Hermes` (fuzzel / Noctalia / Plasma). Official Electron `programs.hermes-agent.desktop` stays off
- imports `homeModules.agents` (do not import agents again on that host)
- limp-mode user oneshots: 19:00 SAST `~/Dropbox/AgentGarden/Scripts/limpMode.sh on`, 07:00 SAST `off`. The script is outside this repo. Both restart Hermes. `Persistent=false` so a missed wall-clock does not catch up at boot
- `denix-rebuild` (`nixosModules.hermesRebuild`) passes `--override-input hermes-agent github:NousResearch/hermes-agent` so each rebuild it runs evaluates upstream HEAD. Plain `nixos-rebuild` and the Sunday timer use the lockfile
- activation creates `~/Hermes` and a placeholder secrets file

The **NixOS** user must set `users.users.<name>.linger = true`. Home Manager cannot enable linger; without it the units die at logout.

Imported from `unisonHome` (Unison). Not on Aurelius.

After the first switch, as that user:

```bash
hermes auth add xai-oauth
```

#### `agents` → `homeModules.agents`

Agent packages. No units of their own.

- Grok Bot from `inputs.grok-bot` (`github:jordangarrison/grok-bot-flake`). Sway starts `grok-bot` when the bin is on PATH. Niri binds it to `Mod+F4` but does not autostart it.
- Claude Code: `pkgs.claude-code` from nixpkgs (unfree native binary, not an npm/nodejs bundle). The nixpkgs build turns off the self-updater; the version moves with `flake.lock`. Sign in with `claude` after the first switch.
- Antigravity CLI: `pkgs.antigravity-cli`. Main program is `agy`, not the IDE.
- imports `homeModules.cursor` (`pkgs.code-cursor`, main program `cursor`). Do not also import cursor on a host that imports agents.

`homeModules.hermes` imports this. `aureliusHome` imports it directly because Aurelius does not import hermes. A host that imports hermes must not also import agents.

#### `jupyter` → `homeModules.jupyter`

JupyterLab in one `python3.withPackages` env (Lab + kernel packages together) plus a `.desktop` launcher.

- packages: jupyterlab, ipykernel, ipywidgets, ipympl, numpy, pandas, polars, pyarrow, matplotlib, seaborn, plotly, scipy, statsmodels, sympy, scikit-learn, tqdm, rich, openpyxl, requests, jupyterlab-vim, catppuccin-jupyterlab 0.2.5 (wheel; not in nixpkgs)
- `jupyterlab-vim` is vi inside the cell (normal / insert / visual). Not notebook command mode. Esc from insert enters normal. Esc from normal leaves the cell. A saved setting under `~/.jupyter/lab/user-settings` still wins
- Lab UI is CSS. Qt/GTK only theme the qutebrowser frame. Default theme is Catppuccin Mocha, brand mauve (same flavor as Plasma). `JUPYTERLAB_DIR` carries `settings/overrides.json`. Notebook rendering layout defaults to `side-by-side` (Shift+R). A theme or layout already saved under `~/.jupyter/lab/user-settings` still wins
- wrapper `jupyter-lab-desktop` starts Lab on `127.0.0.1` with notebook dir `~/Dropbox/Projects` and opens it via `qute-app jupyter <token-url>` (own `--basedir`, passthrough input mode)
- `xdg.desktopEntries.jupyter-lab` → `~/.local/share/applications/jupyter-lab.desktop` (fuzzel, Noctalia, Plasma)
- icon `jupyterlab.svg` under `xdg.dataFile` icons

Import **once** from the host home module. Default/john does not import it.

#### `karousel` (user) → `homeModules.karousel`

See system `karousel` above. Plasma-only.

#### `lanSshClient` / `hermesRemoteWebui` → `user/lan-ssh-client.nix`

Home half of `lanSsh`.

- `homeModules.lanSshClient` on both homes: `programs.ssh.enable`, so Home Manager owns `~/.ssh/config`. Host blocks `Aurelius` / `Unison` (+ lowercase, `.local`) with `IdentityFile ~/.ssh/id_ed25519_lan`, `IdentitiesOnly`, `StrictHostKeyChecking accept-new`. Each host still sets its own `github.com` identity path in that host's `home.nix`
- `~/.ssh/config` is load-bearing: the weekly switch, `git-acp`, the denix-host skill and the tunnel all pass `-F ~/.ssh/config` to skip the system include
- Aurelius only: `homeModules.hermesRemoteWebui` — user unit `hermes-webui-tunnel` does `ssh -N -L 9119:127.0.0.1:9119 Unison`; desktop entry **Hermes (Unison)** opens a `qute-app hermes-remote` instance at `http://127.0.0.1:9119`. Dashboard process stays on Unison

---

## Current hosts (how they opt in)

| Host | System imports | Home imports | Notes |
| --- | --- | --- | --- |
| **Aurelius** | aureliusHardware, myHomeManager, desk, niri, lanSsh, nixLd | catfish, tela, jupyter, agents, quarto, lanSshClient, hermesRemoteWebui | systemd-boot, AMD (`kvm-amd`), `linuxPackages_latest`, user `rebb` with linger (login shell bash), pipewire, printing. core comes from desk (desk → core → sway); ly lists niri and sway. No Xorg. Home attr `aureliusHome` / `rebbAurelius`. `agents` is packages only (Grok Bot, Claude Code); niri binds grok-bot but does not exec it |
| **Unison** | unisonHardware, myHomeManager, office, game, hermesRebuild, lanSsh | catfish, hermes, jupyter, lanSshClient (+ plasma, karousel via sharedModules) | systemd-boot, Intel CometLake-H (`kvm-intel`), `linuxPackages_latest`, user `rebb` with linger and fish login shell, pipewire, printing. NVIDIA GTX 1650 Mobile/Max-Q (TU117) via PRIME offload in `unisonHardware` — proprietary driver, iGPU drives the display, `nvidia-offload <cmd>` wakes the dGPU. Plasma via `office` (Wayland session only). core and sway come from the chain office → plasma → desk → core → sway; ly lists plasma and sway, not Plasma (X11). Sway uses KWallet, KDE Qt theme, and KDE portals except screencast/screenshot (wlr) and notifications (mako). Home attr `unisonHome` / `rebbUnison`. Do not import `tela` or `sway` |
| **Default** | core, defaultHardware, myHomeManager | (bash only) | Template. User `john`. Hostname `default`. Hardware file is empty. See caveat below |
| **Acetus** | core, acetusHardware, myHomeManager, lanSsh | lanSshClient | core only — sway comes from core, not a second sway import. No desk/game/office. grub on `/dev/sda`. `stateVersion` 25.11. nvidia/nouveau blacklisted in `acetusHardware`. Home attr `acetusHome` / `rebbAcetus` |

Aurelius does not import `office` / `plasma` / `karousel`, and no longer imports `core` directly — `desk` pulls it in, and core's sway comes along. Unison imports `office`, which chains through `plasma` → `desk` → `core` → `sway`; do not import `core` or `sway` again on either host.

---

## Day-to-day use

Clone / update, then from the flake root (this repo is often checked out as `~/Dropbox/Projects/Denix`):

```bash
# evaluate / test a host
nixos-rebuild test --sudo --flake .#Aurelius
nixos-rebuild switch --sudo --flake .#Aurelius

nixos-rebuild test --sudo --flake .#Unison
nixos-rebuild switch --sudo --flake .#Unison
```

Agents and the NOPASSWD rules use the outer-sudo form instead, never `--sudo`:

```bash
/run/wrappers/bin/sudo -n /run/current-system/sw/bin/nixos-rebuild test --flake ~/Dropbox/Projects/Denix#Unison
```

Standalone Home Manager (same modules the NixOS system already attaches, minus `sharedModules`):

```bash
home-manager switch --flake .#rebbAurelius    # Aurelius home
home-manager switch --flake .#rebbUnison      # Unison home (no plasma / karousel rice)
```

Fish abbrs on hosts that import `catfish` assume the flake lives at `~/Dropbox/Projects/Denix`.

### First rebuild that pulls Hermes

`nix.settings` in `core` is not active until a generation that contains those settings has switched successfully. Until then:

```bash
nixos-rebuild switch --sudo --flake .#Unison \
  --option extra-substituters https://hermes-agent.cachix.org \
  --option extra-trusted-public-keys hermes-agent.cachix.org-1:jN3pjR50Mxi4SESKC/FIMNM6/LCosvPk2VUwzVvebzU=
```

### First rebuild on Unison (stock installer)

Hostname is still `nixos`, flakes and git are off. As `rebb`:

```bash
nix --extra-experimental-features 'nix-command flakes' run nixpkgs#curl -- \
  -fsSL https://raw.githubusercontent.com/RebbelPigman/Denix/main/scripts/bootstrap-unison.sh \
  -o /tmp/bootstrap-unison.sh
bash /tmp/bootstrap-unison.sh
```

That clones `~/Dropbox/Projects/Denix` (via `nix run nixpkgs#git` if git is missing) and `nixos-rebuild switch --flake ~/Dropbox/Projects/Denix#Unison` with flakes + the Hermes cache flags.

---

## Adding a host

1. Copy `modules/hosts/Default/` to `modules/hosts/<Name>/`.
2. Rename the flake attrs to match the convention (`nixosConfigurations.<Name>`, `nixosModules.<name>Configuration`, `nixosModules.<name>Hardware`, a uniquely named `homeModules.*`).
3. Paste a real `hardware-configuration.nix` into the hardware module (keep the `flake.nixosModules.* = { ... }:` wrapper — do not drop a raw `hardware-configuration.nix` from `nixos-generate-config` at the repo root).
4. In `configuration.nix`, import `core` + hardware + `myHomeManager`, then the feature modules you want (`desk`, `niri` **or** `office`, `game`, …). Set `networking.hostName` equal to the attr name; the rebuild scripts and fish abbrs rely on it.
5. In `home.nix`, import `catfish` (and `tela` on niri, `hermes` only if linger is on). Set `home.stateVersion`. If the host joins the LAN, import `lanSshClient` and add a `github.com` matchBlock there, because Home Manager then owns `~/.ssh/config`.
6. `git add` the new files before evaluating.
7. `nixos-rebuild switch --sudo --flake .#<Name>`

Suggested stacks:

- Niri laptop/desktop: `core` + `desk` + `niri` + optional `game`. Home: `catfish` + `tela`.
- Sway laptop/desktop: `core` + `desk` + optional `game` (sway comes from `core`). Home: `catfish` + `tela`. Do not also import `niri` unless both sessions should show in ly.
- Plasma workstation: `core` + `office` (brings plasma, desk, karousel, rice). Home: `catfish` only — plasma/karousel arrive via `sharedModules`. Do not import `tela` unless you drop Plasma's icon theme.

Do not import both `niri` and `office` unless you want both sessions listed in ly. sway is listed on every host because `core` imports it.

---

## Adding a feature module

1. Create `modules/features/system-programs/<name>.nix` (a configured program), `modules/features/system-setups/<name>.nix` (a host stack, display, office/plasma rice, or timer), or `modules/features/user/<name>.nix`.
2. Export `flake.nixosModules.<name>` or `flake.homeModules.<name>` — a complete Nix expression, never an empty file.
3. `git add` it.
4. Import that name from the host configuration or host home module. Prefer host `imports` over `home-manager.sharedModules` unless every user on every plasma host should get it.

If two modules set the same unique option (`gtk.iconTheme.package`, a single desktop entry rewrite, linger, …), import only one path.

---

## Caveats

- **Default hardware** is a stub. `nixpkgs.hostPlatform` is `x86_64-linux`. Filesystems are not set, and `johnModule` sets no `home.stateVersion`. Whether `nixosConfigurations.Default` and `homeConfigurations.john` pass `nix flake check` is unverified; per-host `nixos-rebuild --flake .#<Host>` does not touch them. Generate and wrap a real hardware file before installing that host. Boot is systemd-boot, kernel `linuxPackages_latest`. `stateVersion` is 26.05. Hostname is `default` (attr `Default`). The configuration attr is `defaultConfiguration`.
- **Plasma vs niri.** Plasma/karousel home modules stay off niri hosts. `tela` stays off `sharedModules` and off Unison — qtct/Fusion fights Plasma's color scheme.
- **Hermes linger.** Aurelius and Unison set `users.users.rebb.linger = true`. A host that imports `homeModules.hermes` without linger will start units that vanish after logout.
- **Hermes revision.** `denix-rebuild` builds Hermes from upstream HEAD; plain `nixos-rebuild` and the Sunday timer build the locked rev. A Sunday switch can move Hermes back to the lockfile.
- **Garbage collection.** There is no `nix.gc`. Every core host collects only through `denix-gc` on its own Sunday run.
- **Evaluation sees git.** Untracked feature files are invisible to `self.nixosModules` / `self.homeModules`.

---

## Inputs worth knowing when editing

| You want to change | Edit |
| --- | --- |
| Shared CLI, fonts, ly, nix settings | `features/system-setups/core.nix` (imports the program files below) |
| File manager / MIME / extra GUI | `features/system-setups/desk.nix` |
| Steam / Heroic / Proton-GE | `features/system-setups/game.nix` |
| Waydroid | `features/system-programs/waydroid.nix` |
| Niri binds, outputs, window rules | `features/system-programs/niri.nix` |
| Sway binds, outputs, window rules, waybar, mako, swaylock wrap + theme | `features/system-programs/sway.nix` |
| Noctalia bar / widgets | `features/system-programs/noctalia.json` |
| Plasma look, shortcuts, kwin rules | `features/system-setups/plasma.nix` (`homeModules.plasma`) |
| Karousel gaps / shortcuts | `features/user/karousel.nix` |
| Office / TeX / Krita | `features/system-setups/office.nix` |
| SSH server, mDNS, authorized keys | `features/system-setups/lan-ssh.nix` |
| `denix-rebuild` | `features/system-setups/hermes-rebuild.nix` |
| Sunday switch + GC, `denix-gc` | `features/system-setups/denix-weekly-switch.nix` |
| fish + kitty shared | `features/user/catfish.nix` |
| GTK icons on niri | `features/user/tela.nix` |
| Hermes / Open WebUI / dashboard launchers | `features/user/hermes.nix` |
| Hermes skill / skin / dashboard theme | `features/user/denix-host/`, `features/user/hermes-catppuccin/` |
| Grok Bot / Claude Code / Antigravity CLI | `features/user/agents.nix` |
| Cursor IDE | `features/user/cursor.nix` |
| JupyterLab + qute-app launcher | `features/user/jupyter.nix` |
| Quarto CLI | `features/user/quarto.nix` |
| qutebrowser, qute-app, Greasemonkey page themes | `features/system-programs/qutebrowser.nix`, `features/system-programs/qutebrowser-userstyles.py` |
| kitty system default conf, TERMINAL | `features/system-programs/kitty.nix` |
| bat theme | `features/system-programs/bat.nix` |
| atuin theme | `features/system-programs/atuin.nix` |
| btop wrap + theme | `features/system-programs/btop.nix` |
| zellij theme, ZELLIJ_CONFIG_DIR | `features/system-programs/zellij.nix` |
| fastfetch modules/theme | `features/system-programs/fastfetch.nix` |
| fzf colors | `features/system-programs/fzf.nix` |
| yazi flavors + openers, imv conf + image MIME, mpv conf + audio/video MIME, vim theme + text MIME + EDITOR/VISUAL | `features/system-programs/yazi.nix` |
| SSH client hosts, Aurelius → Unison dashboard tunnel | `features/user/lan-ssh-client.nix` |
| VirtualBox / Windows 11 Pro | `features/system-setups/windows.nix` |
| Bootloader, users, hostname, linger | `hosts/<Host>/configuration.nix` |
| Disks / initrd | `hosts/<Host>/hardware-configuration.nix` |
| Per-user packages, github.com SSH identity | `hosts/<Host>/home.nix` |


