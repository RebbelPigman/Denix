# Denix

NixOS multi-host flake using [flake-parts](https://github.com/hercules-ci/flake-parts) and [import-tree](https://github.com/vic/import-tree). Shared features live as named `nixosModules.*` / `homeModules.*`; each machine opts in from its host files.

Repo: [github.com/RebbelPigman/Denix](https://github.com/RebbelPigman/Denix)

This file is a map of the tree and how to turn pieces on. Module-level implementation details live in each `.nix` file's header comments. Agent workflow, phrase gates, and pitfalls live in [AGENTS.md](AGENTS.md) and [docs/pitfalls.md](docs/pitfalls.md).

---

## How the flake is wired

`flake.nix` declares inputs and hands every `.nix` file under `modules/` to `flake-parts`:

```nix
outputs = inputs: inputs.flake-parts.lib.mkFlake { inherit inputs; } (inputs.import-tree ./modules);
```

`modules/parts.nix` sets `systems = [ "x86_64-linux" ]`, imports Home Manager's flake module, and wires `perSystem.formatter = pkgs.nixfmt-tree`. Every other `.nix` file under `modules/` is a flake-parts module exporting into:

| Attrset | Purpose |
| --- | --- |
| `flake.nixosConfigurations.<Host>` | Buildable NixOS system (`nixos-rebuild --flake .#<Host>`) |
| `flake.nixosModules.<name>` | Shared system feature, imported by a host configuration |
| `flake.homeModules.<name>` | Shared Home Manager feature, imported by a host home module |
| `flake.homeConfigurations.<name>` | Standalone HM config (optional; used for `home-manager --flake`) |
| `perSystem.packages.<name>` | Wrapped apps and baked assets (`myNiri`, `myNoctalia`, `myFuzzel`, `mySway`, `mySwayConfig`, `myKittyConfig`, `myQutebrowser`, `myQutebrowserConfig`, `quteApp`, `myQuteUserscripts`) |
| `flake.lib.<name>` | Shared Nix helpers and data (`mkHermesDashboard`, `theme`, `localAiShell`) |
| `perSystem.formatter` | `pkgs.nixfmt-tree` (`nix fmt`, 2-space Nix formatting) |

`import-tree` loads **git-tracked** files only. An untracked module does not exist as `self.nixosModules.*` / `self.homeModules.*` and evaluation fails until you `git add` it.

Host `default.nix` files call `nixosSystem` with no `specialArgs`. NixOS modules reach `self` / `inputs` by closing over the flake-parts arguments; Home modules get `inputs` via `myHomeManager`'s `extraSpecialArgs`.

### Flake inputs

| Input | Role |
| --- | --- |
| `nixpkgs` (`nixos-unstable`) | NixOS + package set (system, Home Manager, wrappers) |
| `flake-parts`, `import-tree` | Flake composition and auto-importing `./modules` |
| `home-manager` (`master`) | HM module API (follows `nixpkgs`) |
| `wrapper-modules` | Wrappers for `myNiri`, `myFuzzel`, `mySway` (follows `nixpkgs`) |
| `plasma-manager` | Plasma 6 rice (`homeModules.plasma` / `homeModules.karousel`) |
| `hermes-agent` | Hermes Agent HM module + package (`denix-rebuild` overrides to upstream HEAD). Does not follow `nixpkgs` so cachix hits match |
| `catppuccin-mocha-userstyles` | Stylus UserCSS source for qutebrowser Greasemonkey page themes (`flake = false`) |
| `catppuccin-userstyles` | `catppuccin/userstyles` pinned LESS lib imported by those UserCSS files (`flake = false`) |

---

## Layout

This checkout and all other projects live under `~/Dropbox/AgentGarden/Projects` (moved from `~/Dropbox/Projects` on 2026-12-26, Rebb). `Projects/` is gitignored in the AgentGarden repo.

```
flake.nix / flake.lock
.editorconfig                        # 2-space indentation defaults (no tabs)
AGENTS.md                            # AI agent workflow, phrase gates, and module rules
.claude/settings.json                # Claude Code project tool permissions
docs/
  pitfalls.md                        # deep per-subsystem NixOS/module pitfalls
scripts/
  bootstrap-unison.sh                # first rebuild on stock NixOS installer for Unison
modules/
  parts.nix                          # flake-parts systems + HM flake module + nixfmt-tree formatter
  features/
    system-programs/                 # nixosModules.* + perSystem.packages.* — configured programs
      atuin.nix                      # nixosModules.atuin — Catppuccin Mocha Mauve theme
      bat.nix                        # nixosModules.bat — Catppuccin Mocha theme
      btop.nix                       # nixosModules.btop — hiPrio wrap + Catppuccin Mocha
      fastfetch.nix                  # nixosModules.fastfetch — Catppuccin Mocha config.jsonc
      fuzzel.nix                     # packages.myFuzzel (shared by niri + sway; not a nixosModule)
      fzf.nix                        # nixosModules.fzf — FZF_DEFAULT_OPTS colors
      kitty.nix                      # nixosModules.kitty + packages.myKittyConfig (shared with catfish) + TERMINAL
      kitty-cursor.nix               # nixosModules.kittyCursor + packages.kittyCursor (Kitty cat XCursor theme)
      niri.nix                       # nixosModules.niri + packages.myNiri
      noctalia.toml                  # v5 TOML settings baked into myNoctalia
      noctalia.nix                   # packages.myNoctalia (wrapped v5 pkgs.noctalia; not a nixosModule)
      qutebrowser.nix                # nixosModules.qutebrowser + myQutebrowser / quteApp / myQuteUserscripts
      qutebrowser-userstyles.py      # Stylus UserCSS -> Greasemonkey converter (not a module)
      sway.nix                       # nixosModules.sway + packages.mySway / mySwayConfig + swaylock wrap
      waydroid.nix                   # nixosModules.waydroid (unimported)
      yazi.nix                       # nixosModules.yazi — flavors + openers, themed vim/imv/mpv + MIME + EDITOR/VISUAL
      zellij.nix                     # nixosModules.zellij — theme + ZELLIJ_CONFIG_DIR
    system-setups/                   # nixosModules.* — host stacks, display, SSH, timers
      assets/                        # tracked face.png (~/.face, ~/.face.icon, AccountsService) + wallpaper.png (Sway bg, ~/.wallpaper)
      coms.nix                       # Vesktop (as Discord + Discord icon + Mocha theme), Proton Mail Desktop (Mocha CSS), Nheko
      core.nix                       # floor: denix.* options, TZ/locale/user, ly (Wayland-only), fonts, nix, keyring, program imports + weekly switch
      denix-weekly-switch.nix        # Sunday 20:00 self-switch + denix-gc (imported by core; Unison overrides to Sun 02:00)
      desk.nix                       # DE-agnostic GUI stack (imports core)
      game.nix                       # Steam, Proton-GE, gamescope, gamemode, Heroic, Prism
      gdrive.nix                     # nixosModules.gdrive — rclone Google Drive two-way bisync (/mnt/hdd/GDrive, every 5 min 00:00–06:00 metered window)
      hermes-rebuild.nix             # nixosModules.hermesRebuild — denix-rebuild (Unison)
      home-manager.nix               # nixosModules.myHomeManager
      karousel.nix                   # nixosModules.karousel (system packages)
      lan-share.nix                  # nixosModules.lanShare (Unison NFSv4 server) + nixosModules.lanShareClient (NFSv4 automount client)
      lan-ssh.nix                    # nixosModules.lanSsh — SSH + Avahi mDNS + interactive SSH fish handoff + sudo rules
      matrix-synapse.nix             # nixosModules.matrixSynapse — private Matrix homeserver on loopback (Unison)
      nix-cache.nix                  # nixosModules.nixCache (Unison harmonia binary cache, tailnet only) + nixosModules.nixCacheClient (Aurelius)
      nix-ld.nix                     # nixosModules.nixLd — programs.nix-ld for foreign dynamically linked binaries
      office.nix                     # LibreOffice, TeX, Krita, GIMP, Kdenlive (imports plasma)
      rapl-readable.nix              # nixosModules.raplReadable — chmod 0444 Intel RAPL energy_uj for unprivileged power reads
      plasma.nix                     # nixosModules.plasma + homeModules.plasma (imports desk + karousel)
      remote-desk.nix                # nixosModules.remoteDesk (Unison KRdp server, on demand) + nixosModules.remoteDeskClient (unison-desk launcher)
      tailscale.nix                  # nixosModules.tailscale — tailscale + login prompt (Aurelius, Acetus)
      theme.nix                      # flake.lib.theme — shared Catppuccin Mocha palette (colors/raw), BlexMono/Sarasa fonts, and face/wallpaper assets
      tiny.nix                       # nixosModules.tiny — archived Xorg + i3 + st core (unimported)
      windows.nix                    # nixosModules.windows — VirtualBox + Windows 11 Pro VM (unimported)
      workstation.nix                # nixosModules.workstation — EFI systemd-boot, latest kernel, linger, BT, PipeWire, printing, power
    user/                            # homeModules.*
      agentgarden.nix                # Garden layer on hermes: proxy + dashboard + theme + hermes-<girl> (imports agents, gardendecider)
      gardendecider.nix              # GardenDecider local scorer for Hermes decider-routing (imported by agentgarden)
      hermes.nix                     # homeModules.hermes — generic Hermes Agent base + denix.hermes.* options (keyed, off by default, imported by agents)
      agents.nix                     # Claude Code + Antigravity CLI + Herdr + per-girl launchers (base, keyed, imports hermes)
      catfish.nix                    # shared fish + kitty + neovim checkout + visidata
      cursor.nix                     # wrapped Cursor IDE + extensions + settings/keybindings
      denix.nix                      # homeModules.denix — shared denix.flakePath option (deduplicated via key)
      hermes-catppuccin/             # Hermes CLI skin + dashboard theme YAML
      jupyter.nix                    # JupyterLab + scientific Python env + qute-app launcher
      localai.nix                    # homeModules.localAi — umbrella: llamaCpp + comfyui + training (host import)
      localai-options.nix            # homeModules.localAiOptions — shared denix.localai.* options + flake.lib.localAiShell (GPU lock, wheel env, metered window)
      llama-cpp.nix                  # homeModules.llamaCpp — pinned llama.cpp + local chat launchers (keyed, imported by localAi)
      comfyui.nix                    # homeModules.comfyui — comfyui-* wrappers + on-demand comfyui.service (keyed, imported by localAi)
      training.nix                   # homeModules.training — localai-train* wrappers for LLM / SD LoRA venvs (keyed, imported by localAi)
      localai-requirements-llm.txt   # packages for localai-train-setup llm
      localai-requirements-lora.txt  # torch packages for localai-train-setup lora
      karousel.nix                   # homeModules.karousel — Karousel shortcuts + kwinrc
      lan-ssh-client.nix             # homeModules.lanSshClient + homeModules.hermesRemoteWebui
      garden-watch.nix               # homeModules.gardenWatch (Unison: code-epsilon + garden-service-watch)
      quarto.nix                     # Quarto CLI + ~/Quarto starter project (Catppuccin Mocha)
      tela.nix                       # GTK/Qt Tela-circle + qt6ct/qt5ct setup for niri hosts
  hosts/
    Default/   Aurelius/   Unison/   Acetus/
      default.nix                    # nixosConfigurations.<Host>
      configuration.nix              # nixosModules.<host>Configuration  ← activate system features here
      hardware-configuration.nix     # nixosModules.<host>Hardware
      home.nix                       # homeModules.<host>Home + homeConfigurations.*  ← activate user features here
```

Naming convention (example `Aurelius`): `nixosConfigurations.Aurelius` → `nixosModules.aureliusConfiguration`, `nixosModules.aureliusHardware`, `homeModules.aureliusHome`, `homeConfigurations.rebbAurelius`. (`Default` uses `johnModule` / `john`.)

---

## Module dependency chains

Nothing in `features/` activates itself. Hosts opt in via `imports`, respecting these transitive chains so no module is imported twice:

```
System:
  office ──▶ plasma ──▶ desk ──▶ core ──▶ sway, qutebrowser, kitty, kittyCursor, bat, atuin,
                │                          btop, zellij, fastfetch, fzf, yazi, denixWeeklySwitch
                ├──▶ karousel (system packages)
                └──▶ home-manager.sharedModules: [ homeModules.plasma, homeModules.karousel ]

User:
  agents ──────▶ hermes       (base, deduplicated by key "denix-hermes", inert until enabled)
  agentgarden ──▶ agents      (base, deduplicated by key "denix-agents")
       └──────▶ gardendecider
  cursor ──────▶ agents
  localAi ─────▶ llamaCpp, comfyui, training ──▶ localAiOptions   (all keyed)
```

Rules that fall out of that graph:

- **Import `core` directly only on hosts without `desk` or `office`** (`Acetus`, `Default`). Never import `sway` directly on any host.
- **Pick one of: `agents` alone, `cursor` (+ agents), `agentgarden` (+ agents), or `cursor` + `agentgarden` together.** `agents` is keyed, so the shared import is safe. Never import `gardendecider` alongside `agentgarden`.
- **`localAi` is a host import**, beside `agentgarden` and independent of it (Unison). A host that wants one piece imports `llamaCpp`, `comfyui`, or `training` directly.
- **`hermes` arrives with `agents` but stays off.** It adds no packages or units until `services.hermes-agent.enable = true`, which `agentgarden` sets. A host without the Garden sets it itself (see [Hermes on a non-Garden host](#hermes-on-a-non-garden-host)).
- **Keep Plasma and Niri user themes separate.** `nixosModules.plasma` attaches `homeModules.{plasma,karousel}` via `home-manager.sharedModules` (which standalone `home-manager switch` does not see). Keep `office`/`plasma`/`karousel` off niri hosts, and keep `tela` off Plasma hosts and off `sharedModules` (`gtk.iconTheme.package` is not merge-safe if attached twice).

### System activation — `hosts/<Host>/configuration.nix`

```nix
imports = [
  self.nixosModules.aureliusHardware
  self.nixosModules.myHomeManager
  self.nixosModules.workstation
  self.nixosModules.desk            # pulls core (and sway) — do not also import core
  self.nixosModules.niri
  self.nixosModules.lanSsh
  self.nixosModules.nixLd
];
home-manager.users.rebb = self.homeModules.aureliusHome;
```

Host-only NixOS options (hostname, bootloader overrides, `denix.user`, `system.stateVersion`) stay in `configuration.nix`.

### User activation — `hosts/<Host>/home.nix`

```nix
flake.homeModules.aureliusHome = { ... }: {
  imports = [
    self.homeModules.catfish
    self.homeModules.tela
    self.homeModules.jupyter
    self.homeModules.agents
    self.homeModules.quarto
    self.homeModules.lanSshClient
    self.homeModules.hermesRemoteWebui
  ];
  # host-only SSH github.com identity, shell, stateVersion below
};
```

### Hermes on a non-Garden host

Import `hermes` alone, or use the copy that `agents` / `cursor` already bring in, then enable it in `home.nix`:

```nix
imports = [ self.homeModules.hermes ];   # or agents / cursor

services.hermes-agent.enable = true;
denix.hermes = {
  provider = "xai-oauth";                # default "opencode-go"
  model = "grok-4.7";                    # default "deepseek-v4.1-flash"
  # baseUrl = null;                      # provider URL override
  # fallbackProviders = [ ];             # default: three openrouter models
  # extraSettings.display.skin = "...";  # any other config.yaml key
};
```

This gives the CLI and the gateway user unit with state in `~/Hermes` (`denix.hermes.home`). The proxy, dashboard, theme, and `hermes-<girl>` launchers come only with `agentgarden`.

The host also needs:

- `users.users.<name>.linger = true` in `configuration.nix` (`workstation` sets it).
- Hermes cachix, which `core` configures. The [first rebuild](#first-rebuild-pulling-hermes-before-cores-nixsettings-is-active) passes it on the command line.
- Credentials for the chosen provider (`hermes auth add xai-oauth` for Grok), and `OPENROUTER_API_KEY` for the default fallbacks. `hermes` alone loads no secrets file, so point `services.hermes-agent.environmentFiles` at one.

---

## Module reference

### System modules

| Module | What it provides | Key caveats / notes |
| --- | --- | --- |
| `core` | `options.denix.{user,flakePath}` (defaults `"rebb"`, `"/home/<user>/Dropbox/AgentGarden/Projects/Denix"`), default timezone (`Africa/Johannesburg`), locale (`en_ZA.UTF-8`), primary user (`wheel`, `networkmanager`), `ly` (Wayland-only, empty xsessions dir) with autologin of `denix.user` into the host's default session (Plasma on Unison, niri on Aurelius, sway elsewhere), `packages.lockAfterStart` (`lock-after-start`: on an `ly-autologin` session only, waits for user units and autostart jobs to settle, then runs the desktop's locker), `gnome-keyring`, NetworkManager, polkit, `allowUnfree`, flakes, Hermes cachix, BlexMono + Sarasa Gothic fonts, base CLI tools (incl. hardware, disk, network, and Nix diagnostics: `smartctl`, `nvme`, `sensors`, `lspci`, `lsusb`, `mtr`, `duf`, `nix-tree`, `nvd`), plus imports `sway`, `denixWeeklySwitch`, and the `system-programs` CLI/viewer/browser modules | First rebuild needing Hermes cache must pass `--option extra-substituters` / `--option extra-trusted-public-keys` on the CLI. Autologin types no password at PAM, so KWallet / gnome-keyring are not unlocked by login |
| `workstation` | Shared EFI workstation defaults (`lib.mkDefault`): `systemd-boot`, `linuxPackages_latest`, `users.users.<denix.user>.linger`, Bluetooth, printing, PipeWire (PulseAudio off), `power-profiles-daemon`, `upower`, `rtkit` | Composes alongside `desk` or `office` without re-importing `core`; legacy-GRUB or headless hosts omit it |
| `qutebrowser` | `packages.myQutebrowser` (Catppuccin Mocha + Vimium-whitelist keymap), `packages.quteApp` (`qute-app <name> <url>`), `packages.myQuteUserscripts` (compiled from `catppuccin-mocha-userstyles` via `qutebrowser-userstyles.py`), web MIME defaults | Userscripts link into `~/.local/share/qutebrowser/greasemonkey/catppuccin` via `systemd.user.tmpfiles.rules`; Discord & Stylus UI styles are skipped |
| `sway` | `packages.mySway` (wrapped with `packages.mySwayConfig`), shared `packages.myFuzzel`, mako, `makoctl` wrapper, Catppuccin `swaylock` wrapper, lid-switch inhibitor, session launcher (`dropbox`), autologin lock (`lock-after-start swaylock -f`, no grace), all 3 workspaces (`Browser`, `Desk`, `Drawr`) tabbed | Branches on `services.desktopManager.plasma6.enable`: lean hosts use `qt6ct`/`adw-gtk3-dark` + `wlr`/`gtk` portals; Plasma hosts switch to `kde`/`Breeze`, KWallet (`gnome-keyring` forced off), and `ksecretd`/`kded6`/`pam_kwallet_init` hook |
| `niri` + `noctalia` + `fuzzel` | `packages.myNiri` (starts `myNoctalia` + `dropbox`, then on autologin locks via `lock-after-start -p noctalia noctalia msg session lock`, xwayland-satellite, named workspaces `Browser` / `Desk` / `Drawr`, binds incl. `Mod+D` `myFuzzel`, `Mod+F4` cursor, `Mod+F5` qutebrowser, `Mod+F8` obsidian, `Mod+F9` vesktop (Discord), `Mod+F10` proton-mail), `packages.myNoctalia`, `packages.myFuzzel` | Window rules place Brave/Chrome on `Browser`; Obsidian, qutebrowser, `qute-*`, Cursor, and Proton VPN on `Desk`; `kitty-drawr`, Steam, Vesktop, Proton Mail, and Nheko on `Drawr` (Vesktop/Proton Mail/Nheko 85% wide, `kitty-drawr` 70%). `myNoctalia` wraps `pkgs.noctalia` (v5) with `NOCTALIA_CONFIG_HOME` built from `noctalia.toml` + `flake.lib.theme` and validated at build time with `noctalia config validate` |
| `yazi` | Catppuccin Mocha flavor, openers (`edit` → themed `vim`, `open` → `myQutebrowser`, `play` → `mpv`), themed `vim`/`mpv`/`imv` configs, `EDITOR`/`VISUAL=vim`, image/audio/video/text MIME defaults | `desk` overrides text MIME defaults to Kate with `lib.mkForce` |
| `kitty`, `bat`, `atuin`, `btop`, `zellij`, `fastfetch`, `fzf` | Catppuccin Mocha system defaults for each terminal/CLI tool (`TERMINAL=kitty`, `ZELLIJ_CONFIG_DIR=/etc/zellij`, `FZF_DEFAULT_OPTS`, `hiPrio` `btop` wrap) | `catfish`'s `~/.config/kitty/kitty.conf` includes `packages.myKittyConfig` and sets `shell fish` |
| `kittyCursor` | Kitty black cat XCursor theme (art by Noiire, commissioned by Ziron; Linux port from the KDE Store) fetched from `RebbelPigman/KittyCursor` into `/run/current-system/sw/share/icons/Kitty`; `XCURSOR_THEME=Kitty` default | Sway exports `XCURSOR_THEME=Kitty` (size 48), niri `cursor.xcursor-theme = "Kitty"` (size 24), plasma-manager `workspace.cursor` Kitty 48 |
| `desk` | `gvfs`, Nautilus, Kate, Zathura, qBittorrent, Anki, Obsidian, Dropbox, Brave, Chrome, media/archive/Wayland utilities, desktop MIME defaults, `denix-wallpapers-sync` user service (`~/Wallpapers` ↔ `RebbelPigman/catppuccin-mocha-wallpapers`) | Pulls `core` |
| `plasma` + `karousel` | Plasma 6 (Wayland), KDE utilities, NeoChat (Matrix), Catppuccin KDE mocha/mauve, Karousel + `kwin-script-geometry-change`; `homeModules.{plasma,karousel}` apply plasma-manager rice (Scratchy, Breeze/GTK fix, BlexMono, KScreenLocker `LockGrace = 0` + autologin lock autostart entry (`org.freedesktop.ScreenSaver.Lock` via `lock-after-start`), 3 desktops `Browser`/`Desk`/`Drawr`, KWin + Karousel window rules and shortcuts mirroring Niri) | Pulls `desk` + `karousel`; attaches home rice via `sharedModules` |
| `office` | LibreOffice-qt6, Hunspell en-GB/en-US, pdfarranger, TeXstudio, `texliveMedium` + math/bib packages, Ghostscript, Poppler, Krita, GIMP, Kdenlive | Pulls `plasma` |
| `game` | Steam (Remote Play + LAN transfer firewall open, dedicated server closed, `proton-ge-bin`), `gamescope`, `gamemode`, Heroic, Prism Launcher, `pipewire.alsa.support32Bit` | Hosts still enable PipeWire themselves |
| `coms` | Vesktop (renamed `Discord` with Discord icon, tray icon, and Catppuccin Mocha Mauve theme), Proton Mail Desktop (with Catppuccin Mocha Mauve CSS compiled from `catppuccin-mocha-userstyles` injected into `app.asar`), Nheko (Matrix), Proton VPN (GTK app) | Keeps `Exec=vesktop` and `StartupWMClass=Vesktop` so WM rules match; Vesktop wrapper seeds `settings.json` on first launch without clobbering existing settings |
| `myHomeManager` | NixOS Home Manager integration (`useGlobalPkgs`, `useUserPackages`, `overwriteBackup`, forwards `inputs`, propagates `denix.flakePath` via `sharedModules`) | Host sets `home-manager.users.<name>` |
| `lanSsh` | Key-only OpenSSH, Avahi mDNS (`*.local`), `/etc/hosts` pins for the tailnet names of Unison (`100.108.173.102`) and Aurelius (`100.124.8.69`), authorized LAN keys for `denix.user`, `programs.fish.enable` + bash interactive-SSH handoff to fish, NOPASSWD sudo for `nixos-rebuild`, `denix-gc`, and `nix-collect-garbage --delete-older-than 30d` | Login shell stays bash so non-interactive `ssh`/`scp`/`rsync` work cleanly; interactive SSH hands off to `fish`. Raw `nixos-rebuild` NOPASSWD is required by remote SSH rebuilds. `lanSshClient` Host blocks for Unison and Aurelius use the ts.net names, so ssh works on the LAN and over the tailnet |
| `gdrive` | `rclone`, `rclone-gdrive-bisync.{service,timer}` keeping a local ext4 mirror of `gdrive:` at `/mnt/hdd/GDrive` (every 5 min from 00:00 to 05:55 only — the metered window — with no boot or `Persistent` catch-up, `--drive-skip-gdocs`, `--resilient --recover`, bisync state in `/mnt/hdd/.cache/rclone/bisync`), plus user tmpfiles symlinks `~/GDrive`, `~/Documents`, and `~/Pictures` into `/mnt/hdd/GDrive` | First run auto-seeds with `--resync --resync-mode path2` from `gdrive:`; requires remote `gdrive` in `~/.config/rclone/rclone.conf` (skips cleanly via `ExecCondition` until configured) |
| `lanShare` / `lanShareClient` | `lanShare`: NFSv4.1/4.2-only server (TCP 2049) exporting `/mnt/hdd/Share` (`fsid=1`) and `/mnt/hdd/GDrive` (`fsid=2`) to LAN `192.168.0.0/16` and tailnet `100.64.0.0/10` squashed to `rebb:users` (`1000:100`), plus user tmpfiles symlinks `~/Share`, `~/Videos`, `~/Wallpapers`, and `~/Downloads`. `lanShareClient`: NFSv4.2 `soft` systemd automounts from `unison.sokoke-saurolophus.ts.net` (tailnet IP `100.108.173.102` pinned in `/etc/hosts` because `--accept-dns=false`) to `/mnt/unison/{Share,GDrive}`, symlinks `~/Share`, `~/Videos`, `~/GDrive`, `~/Documents`, `~/Downloads`, and `~/Pictures` to the shares — no local copies, no flusher timer | Keeps `/mnt/hdd/Dropbox` unexported; client leaves `~/Wallpapers` as the local git checkout; mounts need Tailscale up (work on LAN and off it) |
| `remoteDesk` / `remoteDeskClient` | On-demand remote desktop, for finishing sign-ins in Unison's browser while away. `remoteDesk` (Unison): KRdp settings in `krdpserverrc` (system-password login, mirrors the live Plasma session), a persistent self-signed TLS cert in `~/.local/share/krdp` (generated on activation when missing), and TCP 3389 opened on `tailscale0` only. `remoteDeskClient` (Aurelius): FreeRDP and `unison-desk` (**Unison Desktop** in fuzzel), which starts KRdp on Unison over SSH, opens the desktop, and stops KRdp when the window closes | KRdp never starts at login. Log in with the Unison system password. To renew the cert (valid 10 years), delete `~/.local/share/krdp` on Unison and rebuild, and remove Unison's old pinned cert under `~/.config/freerdp/` on Aurelius (`/cert:tofu` denies a changed cert instead of asking); the next connect pins the new one. Needs Tailscale up on both hosts, `plasma` on the server, and `lanSsh` + `lanSshClient` on the client. If the connection dropped before the launcher could stop KRdp, run `ssh -F ~/.ssh/config Unison systemctl --user stop app-org.kde.krdpserver.service` |
| `nixCache` / `nixCacheClient` | Signed Nix binary cache, so Aurelius copies paths Unison already has instead of downloading or building them. `nixCache` (Unison): harmonia serving the local store on TCP 5000, opened on `tailscale0` only, signed with `~/.local/share/harmonia/sign.key`, priority 30 so clients ask it before cache.nixos.org (40). `nixCacheClient` (Aurelius): adds `http://unison.sokoke-saurolophus.ts.net:5000` and the public key `unison-garden-1:gqzQC+HbiVTFocLCXoLuiC6Oww0uTcq1BTKjBUKZNkM=`, and lowers `connect-timeout` from 30 s to 2 s (for every cache) so an unreachable Unison is skipped quickly | Needs Tailscale up on both hosts and `lanSsh` on the client; otherwise Nix uses the other caches. The signing key is not in the repo and the server does not start without it. If it is lost, make a new one on Unison with `nix key generate-secret --key-name <new name>` (mode 0600), put the output of `nix key convert-secret-to-public` in `nix-cache.nix`, and rebuild both hosts |
| `hermesRebuild` | `denix-rebuild {test\|boot\|switch}` (builds as `rebb` with `--override-input hermes-agent github:NousResearch/hermes-agent`, activates via `systemd-run`) + NOPASSWD sudo for `nixos-rebuild` / `denix-rebuild` | Never pass `--sudo` to `nixos-rebuild`; outer `sudo` is required |
| `denixWeeklySwitch` | Sunday 20:00 `Persistent = true` timer (Unison overrides it to Sunday 02:00, `Persistent = false`, to stay in its metered 00:00–06:00 window) (Unison only: `git pull --ff-only` as checkout owner → `nix flake update --override-input nixpkgs github:NixOS/nixpkgs/<nixos-unstable channel-tested rev>` (rev read from `channels.nixos.org/nixos-unstable/git-revision`; never branch head — its outputs are not in cache.nixos.org), lock committed and pushed to GitHub → `nixos-rebuild switch` from the checkout; every other host: `nixos-rebuild switch --refresh` from `github:RebbelPigman/Denix#ATTR`; all verified against `readlink -f /run/current-system`, then `denix-gc`), plus `denix-gc` binary (30d GC + `switch-to-configuration boot` to prune ESP entries) | Imported by `core`; skips cleanly if `/home/rebb/Dropbox/AgentGarden/Projects/Denix` is absent; writes outcome to `/var/lib/denix-weekly-switch/status` (Hermes cron `denix-weekly-report` reads it Monday 07:00) |
| `matrixSynapse` | Matrix homeserver `garden.internal`: Synapse + PostgreSQL 17 on `127.0.0.1:8008`, no federation or open registration, media on `/mnt/hdd/Matrix/media_store`, `matrix-synapse-secrets.service` (writes `/var/lib/matrix-synapse/secrets.yaml` once), `matrix-synapse-backup.timer` (daily 04:15 dump + keys to `/mnt/hdd/Matrix/backups`, 14 days) | Clients on Unison use `http://127.0.0.1:8008` as homeserver URL. From another machine: `ssh -N -L 8008:127.0.0.1:8008 Unison`, then the same URL. Synapse still binds loopback only; once Tailscale is logged in, tailnet devices reach the same server at `https://unison.<tailnet>.ts.net` (`tailscale serve` → Nginx `127.0.0.1:8010` → Synapse), and `.well-known/matrix/client` points clients there |
| `nixLd` | `programs.nix-ld.enable = true` | Lets downloaded dynamically linked binaries (e.g. Cursor's Google Antigravity extension backend) run on NixOS |
| `raplReadable` | udev rule + `rapl-readable.service` oneshot: `chmod 0444` on `powercap/intel-rapl:*/energy_uj` (read-only energy counter only, no limits touched) | Lets unprivileged monitors (Eta health report, btop) read CPU package watts on AC; sysfs default is `0400` since CVE-2020-8694 |
| `waydroid` *(unimported)* | `waydroid-nftables` + `net.ipv4.ip_forward = 1` (does not enable `networking.nftables`) | First setup after switching: `sudo waydroid init -s GAPPS && sudo systemctl start waydroid-container && waydroid session start && waydroid show-full-ui` |
| `windows` *(unimported)* | VirtualBox + PUEL Extension Pack, `kvm.enable_virt_at_load=0`, `denix-windows-vm {ensure\|install\|status}`, OEM ACPI `MSDM` table passthrough, `options.denix.windows.*` | Reboot required after enabling for `kvm.enable_virt_at_load=0`. State/keys stay in `/var/lib/denix-windows` (mode 700, off-repo). Defaults: 8192 MB RAM, 4 CPUs, 100 GiB VDI |
| `tiny` *(unimported)* | Archived legacy Xorg + i3 + st + rofi core | Conflicts with `core` (`xserver.enable = false`) |

### User modules (`modules/features/user/`)

| Module | What it provides | Key caveats / notes |
| --- | --- | --- |
| `denix` | Declares Home Manager `options.denix.flakePath` (default `"${config.home.homeDirectory}/Dropbox/AgentGarden/Projects/Denix"`) | Deduplicated via `key`; imported by `myHomeManager`, `catfish`, and `agentgarden` so standalone HM works too |
| `catfish` | `fish` (aliases `ff`/`yz`/`vi`/`vim`, abbrs `nixos-test`, `nixos-switch`, `git-acp`, Hermes launchers, `zoxide` and `direnv` hooks), `kitty` (`shell = "fish"`, Catppuccin Mocha, tall layout/maps), `neovim` (activation clones/fast-forwards `RebbelPigman/nvim` into `~/.config/nvim`), `visidata` + `.visidatarc`, CLI tools `ripgrep`, `yq`, `glow`, `delta` (not wired into git), `just`, `uv`, `shellcheck`, `shfmt`, `iamb` (Matrix terminal client) | Abbrs use `denix.flakePath` and assume hostname equals flake attr |
| `tela` | GTK `adw-gtk3-dark` + `Tela-circle-dark`, Qt `qt6ct`/`qt5ct` Fusion setup referencing Noctalia's `qt6ct/colors/noctalia.conf`, forces `QT_QPA_PLATFORMTHEME=qt6ct` | Activation overwrites `qt6ct.conf` / `qt5ct.conf` every run (leave `colors/noctalia.conf` unmanaged). Import once on niri hosts only |
| `hermes` | Generic Hermes Agent base: the upstream HM module plus `denix.hermes.{home,provider,model,baseUrl,fallbackProviders,extraSettings}` (defaults `~/Hermes`, `opencode-go` / `deepseek-v4.1-flash`, three `openrouter` fallbacks). When enabled: CLI, gateway user unit with `systemd` plus CLI tools (text, archive, network, diagnostics) on its PATH, no desktop app, no backend, `terminal.cwd = "."` | Keyed (`denix-hermes`), imported by `agents`, off until `services.hermes-agent.enable = true`. Set `config.yaml` keys through `extraSettings`, not `services.hermes-agent.settings` |
| `agentgarden` | Garden layer over `hermes`: sets `services.hermes-agent.enable = true` and keeps its default provider/model, `gateway.multiplex_profiles`, `approvals.mode = smart`, `HERMES_MANAGED_DIR` (`agent.reasoning_overrides` for `grok-4.3`..`4.7`), Catppuccin skin/dashboard theme seeded to all profiles, `gardendecider` scorer (`:18421`), `hermes-proxy` (`:8645`), Web Dashboard (`:9119`) + `qute-app` desktop entry, limp-mode timers removed (`limpmode-on` 2026-12-15, `limpmode-off` 2026-12-17; limp mode off permanently, external `~/Dropbox/AgentGarden/Scripts/limpMode.sh` left for manual use), `hermes-<girl>` (Hermes CLI with `-p <girl>`, started in her Garden folder; girls with `hermes = true` in `flake.lib.gardenGirls`) | Pulls `agents` and `gardendecider`. Host must set `users.users.<name>.linger = true`. `~/Hermes/secrets.env` holds `API_SERVER_KEY` (API server, `:8642`), the main provider's key, and `OPENROUTER_API_KEY` (fallbacks). First run: `hermes auth add xai-oauth` for `hermes-proxy` |
| `gardendecider` | `gardendecider.service` user unit: GardenDecider v1 scorer on `127.0.0.1:18421`, Nix Python (`numpy`, `scipy`, `scikit-learn`, `joblib`), code/model/thresholds from `~/Dropbox/AgentGarden/Projects/GardenDecider`, `Before=hermes-agent.service`, `MemoryMax=600M`. The `decider-routing` plugin fails open to the mid tier when it is down | Imported by `agentgarden`. Do not import separately |
| `agents` | `claude-code` (unfree native binary, updates via `flake.lock`), `antigravity-cli` (`agy`, wrapped to keep its login token in a file instead of KWallet), `herdr`, per-girl launchers `code-<girl>` (claude) and `agy-<girl>` (agy) that start in `~/Dropbox/AgentGarden/Members/<Girl>` (girls listed in `flake.lib.gardenGirls`, defined in `agents.nix`) | Base module, deduplicated by `key = "denix-agents"`; imports `hermes` (off by default); imported by `cursor` and `agentgarden`, or alone. Add a new girl to `flake.lib.gardenGirls` (`hermes = true` if she has a Hermes profile) |
| `localAi` | Umbrella over `llamaCpp`, `comfyui`, and `training`; no packages of its own. Shared options (from `localAiOptions`): `denix.localai.cudaArch` (default null; Unison `"7.5"`), `usePrimeOffload` (default false; Unison true), `gpuLockFile` (default `~/.cache/localai-gpu.lock`) | Import from the host's `home.nix` only. See [Local AI](#local-ai) for usage |
| `llamaCpp` | upstream llama.cpp `b13527` (1.2.0, pinned over nixpkgs 1.1.0, which lacks the Qwen4 `qwen4` pre-tokenizer), `llama-cli`/`llama-server`/`llama-bench` in `home.packages`, `~/Models/llama` via user tmpfiles, and launchers `qwen-2b` (Qwen3.5-2B, 64k f16 KV) / `qwen-new` (Qwen4-35B-A3B, 32k q8_0 KV) / `qwen-4b` (Qwen3.5-4B Uncensored Aggressive, 16k q8_0 KV) / `gemma4-e4b` (Gemma-4-E4B Heretic, 8k f16 KV) / `qwen-unc` (Qwen3.5-35B-A3B Uncensored Aggressive IQ4_XS, `--n-cpu-moe 40`, 8k q8_0 KV, ~23.5 t/s warm, slow first load from NVMe), plus the old names `qwen3.5` / `qwen4` / `qwen3.5-4b` / `qwen3.5-35b` until about 2027-01-08. Options `denix.localai.llama.{cudaSupport,modelDir,personaDir,chats}`. With `personaDir` set (Unison: the Garden PersonaVault), `<name> [persona]` loads `<personaDir>/<persona>.md` via `-sysf` (case-insensitive; `README`, `_TEMPLATE`, `index` skipped) and fish completes the names | CPU build unless `cudaSupport = true` (Unison: `CMAKE_CUDA_ARCHITECTURES=75`, compiled locally, no CUDA binary cache). Keep models on NVMe, never `~/Dropbox`. Qwen4 GGUFs (`qwen4exp`) need `--ple` or the `-00002` table shard; keep the table on CPU with `-ot per_layer_token_embd=CPU` |
| `comfyui` | `comfyui-{start,stop,run,setup,update,pip}` around a mutable checkout and uv venv in `~/AI/ComfyUI/{app,venv}`, and `comfyui.service` (`127.0.0.1:8188`, on demand). Options `denix.localai.comfyui.{dir,outputDir,host,port,extraArgs,python}`. By default images go to `<dir>/output` and `extraArgs` is empty; Unison sets `/mnt/hdd/AI/ComfyUI/output` and `--lowvram --disable-smart-memory --fp32-vae` | Never starts by itself. The service cannot see `~/Hermes`, `~/.ssh`, `~/Dropbox`, `~/.gemini`, `~/.claude`, `~/.config/{rclone,gh}`, or `~/.local/share/kwalletd`; `comfyui-run` in a terminal has no such isolation |
| `training` | `localai-train`, `localai-train-setup`, `localai-train-pip` for two venvs in `~/AI/train`: `llm` (unsloth, peft, trl) and `lora` (kohya-ss `sd-scripts`). Options `denix.localai.training.{dir,dataDir,hfCache,tools,python}` (`python` defaults to `python312`). `dataDir` defaults to `~/AI/train/data` and `hfCache` to `~/AI/train/hf` (Unison: `/mnt/hdd/AI/train`, `/mnt/hdd/AI/hf`). `HF_HOME` is `hfCache`, and models land in its `hub/` subfolder | Manual only: no services and no downloads during activation. `torch` and `torchvision` install from prebuilt wheels only, so an install without a matching wheel fails instead of compiling |
| `cursor` | `code-cursor` (`--classic`) wrapped with Catppuccin Mocha, Google Antigravity, VSCodeVim, `anysphere.remote-ssh` (Cursor gallery), and `anthropic.claude-code` (nixpkgs); manages `~/.config/Cursor/User/{settings,keybindings}.json` (theme, fish terminal, `alt+l`); removes stale `~/.gemini/bin/agy` override symlinks | Imports `agents`. Pair with `nixosModules.nixLd` so Google Antigravity's downloaded backend can execute |
| `jupyter` | Unified `python3.withPackages` env (JupyterLab, numpy/pandas/polars/pyarrow/scipy/statsmodels/sympy/scikit-learn/matplotlib/seaborn/plotly, `jupyterlab-vim`, `catppuccin-jupyterlab` 0.2.5 wheel), `overrides.json` (Mocha mauve, side-by-side), `jupyter-lab-desktop` (`127.0.0.1` + `qute-app jupyter` in passthrough mode) + desktop entry | Saved settings under `~/.jupyter/lab/user-settings` still win over `overrides.json` |
| `quarto` | `pkgs.quarto` publishing CLI, `quarto-preview <dir>` wrapper (foreground `quarto preview` in a terminal, with a quiet `xdg-open` shim that hides browser noise), `quarto-open [dir]` wrapper (default `~/Quarto`; no terminal, preview runs in the user service `quarto-preview.service` at `http://127.0.0.1:4179/`), starter project in `~/Quarto` (`_quarto.yml`, `index.qmd`), Catppuccin Mocha theme `~/Quarto/theme/catppuccin-mocha.scss` generated from `flake.lib.theme` (same palette as kitty) | Run `quarto-open` (`Mod+F11` in `niri.nix` runs `quarto-open ~/Dropbox/AgentGarden/Projects/Eduvos`; fish alias `qedu`): the page opens in the default browser (Brave, `Browser` workspace) and takes focus. Stop the preview with `systemctl --user stop quarto-preview.service`. Other folders, e.g. `quarto-open ~/Dropbox/Obsidian`, need a `_quarto.yml`. Activation creates the starter files only when missing and always refreshes the theme. To theme another project, copy `theme/` and the `theme:` line from `_quarto.yml` |
| `karousel` | `plasma-manager` Karousel tiling shortcuts, gaps, preset widths, window rules | Plasma-only; attached by `nixosModules.plasma` `sharedModules` |
| `lanSshClient` / `hermesRemoteWebui` | `lanSshClient`: HM-managed `~/.ssh/config` (`programs.ssh.settings`) with `Acetus`/`Aurelius`/`Unison` LAN blocks (`id_ed25519_lan`). `hermesRemoteWebui` (Aurelius): `hermes-webui-tunnel` (`ssh -N -L 9119:127.0.0.1:9119 Unison`) + **Hermes (Unison)** `qute-app` launcher | `~/.ssh/config` is load-bearing (`-F ~/.ssh/config` skips the system include). Each host adds its own `programs.ssh.settings."github.com"` in `home.nix` |
| `gardenWatch` | Unison-only user units outside Hermes: `code-epsilon.service` (`claude remote-control --name code-epsilon --permission-mode auto` in `~/Dropbox/AgentGarden/Members/Epsilon`, `Restart=always`, stdout discarded) and `garden-service-watch.service` + `.timer` (runs `~/Dropbox/AgentGarden/Scripts/check-and-restart-services.sh` every 15 min, 07:00-20:45, 15 min start timeout) | Imported only by `unisonHome`. Neither unit depends on or is ordered after `hermes-agent.service` |

---

## Current hosts

| Host | System imports | Home imports | Notes |
| --- | --- | --- | --- |
| **Aurelius** | `aureliusHardware`, `myHomeManager`, `workstation`, `desk`, `niri`, `coms`, `lanSsh`, `lanShareClient`, `remoteDeskClient`, `nixCacheClient`, `nixLd`, `tailscale` | `catfish`, `tela`, `jupyter`, `cursor`, `quarto`, `lanSshClient`, `hermesRemoteWebui` | EFI workstation (systemd-boot, AMD `kvm-amd`, `linuxPackages_latest`, `rebb` with linger, PipeWire, BT, printing). `desk → core → sway`, so `ly` lists niri and sway. Home attr `aureliusHome` / `rebbAurelius` |
| **Unison** | `unisonHardware`, `myHomeManager`, `workstation`, `office`, `game`, `coms`, `hermesRebuild`, `lanSsh`, `gdrive`, `lanShare`, `remoteDesk`, `nixCache`, `raplReadable`, `matrixSynapse` | `catfish`, `agentgarden`, `localAi`, `cursor`, `jupyter`, `quarto`, `lanSshClient`, `gardenWatch` (+ `plasma`, `karousel` via `sharedModules`) | EFI workstation (systemd-boot, Intel CometLake-H `kvm-intel`, `linuxPackages_latest`, NVIDIA GTX 1650 Mobile PRIME offload `nvidia-offload <cmd>`, `rebb` with linger, PipeWire, BT, printing, `/mnt/hdd` ext4 HDD with `~/Dropbox` bind-mount, rclone GDrive, NFSv4 share). `office → plasma → desk → core → sway`, so `ly` lists Plasma (Wayland) and sway. Home attr `unisonHome` / `rebbUnison` |
| **Acetus** | `acetusHardware`, `core`, `myHomeManager`, `lanSsh` | `lanSshClient` | Lean `core` + sway host (no `workstation`/`desk`/`game`/`office`), GRUB on `/dev/sda`, `stateVersion` 25.11, `nvidia`/`nouveau` blacklisted, bash login shell (`lanSsh` hands interactive SSH to fish). No `github.com` SSH identity configured yet. Home attr `acetusHome` / `rebbAcetus` |
| **Default** | `core`, `defaultHardware`, `myHomeManager`, `workstation` | *(bash only)* | Template. `denix.user = "john"`, hostname `default` (attr `Default`), `stateVersion` 26.05. Placeholder root FS (`/dev/disk/by-label/nixos`) and `home.stateVersion = "26.05"` so `nix flake check` passes; replace hardware config before installing |

### Host hardware

| Host | Model | CPU | GPU | RAM | Drives |
| --- | --- | --- | --- | --- | --- |
| **Aurelius** | Lenovo ThinkPad L14 Gen 1 (`20U6S28K05`) | AMD Ryzen 5 4500U (6C/6T @ 4.00 GHz) | AMD Radeon Vega Mobile (iGPU) | 12 GiB (11.0 GiB usable) | 1 TB WD Green SN3000 NVMe (730.5 GiB LUKS2/Btrfs NixOS + 199.1 GiB NTFS + 1 GiB `/boot`) |
| **Unison** | HP Pavilion Gaming Laptop 16-a0xxx | Intel Core i5-10300H (4C/8T @ 2.50–4.50 GHz) | Intel CometLake-H UHD (`i915`) + NVIDIA GeForce GTX 1650 Mobile / Max-Q (PRIME offload) | 32 GiB (31.1 GiB usable) | 256 GB Samsung PM991a NVMe (`/` ext4 + `/boot` vfat) + 2 TB Seagate `ST2000LM007` SATA HDD (1.8 TiB ext4, `/mnt/hdd`) |

---

## Day-to-day use

From the flake root (`~/Dropbox/AgentGarden/Projects/Denix`):

```bash
# test / switch a host
nixos-rebuild test --sudo --flake .#Aurelius
nixos-rebuild switch --sudo --flake .#Aurelius

nixos-rebuild test --sudo --flake .#Unison
nixos-rebuild switch --sudo --flake .#Unison
```

*(For automated / agent rebuilds using NOPASSWD sudo and phrase gates, see [AGENTS.md](AGENTS.md).)*

Standalone Home Manager (same modules minus NixOS `sharedModules`):

```bash
home-manager switch --flake .#rebbAurelius
home-manager switch --flake .#rebbUnison      # no plasma / karousel rice
home-manager switch --flake .#rebbAcetus
```

### Local AI

`localAi` on Unison gives local chats, ComfyUI, and LoRA training on the GTX 1650 (4 GB).

```bash
# chats: <name> [persona] [llama-cli args]
qwen-4b
qwen-4b eta

# ComfyUI, http://127.0.0.1:8188
git clone https://github.com/comfyanonymous/ComfyUI ~/AI/ComfyUI/app   # once, if missing
comfyui-setup                       # create or repair the venv, install requirements
comfyui-start
comfyui-stop
comfyui-run --verbose               # foreground instead of the service
comfyui-update                      # git pull + requirements
comfyui-pip install <package>       # uv pip in the venv

# training: llm = unsloth/peft/trl, lora = kohya-ss sd-scripts
localai-train-setup llm
localai-train llm my_finetune.py --epochs 1
localai-train lora accelerate launch ~/AI/train/sd-scripts/train_network.py ...
localai-train-pip llm list
```

- **One GPU job at a time.** The chat launchers, `comfyui-run` / `comfyui.service`, and `localai-train` share one lock file. A second chat launcher, `comfyui-run`, or `localai-train` prints "GPU busy" and exits 75. `comfyui-start` exits 1 instead, because the lock is refused inside the service; its journal has the "GPU busy" line. ComfyUI holds the lock until `comfyui-stop`. Plain `llama-cli` and `llama-server` do not take the lock.
- **Metered window.** `comfyui-{setup,update,pip}` and `localai-train-{setup,pip}` start only between 00:00 and 05:59 SAST. Add `--anytime` to override; for the `localai-train-*` commands it goes after the tool name (`localai-train-setup llm --anytime`, `localai-train-pip llm install x --anytime`). The check runs at the start, so a long download can continue past 06:00.
- **Training limits.** 4 GB of VRAM is enough for small QLoRA runs (roughly 1–3B models, short sequences, batch size 1) and SD 1.5 LoRAs at 512px with gradient checkpointing. SDXL and Flux training are out of reach. Use `fp16`: Turing has no native `bf16`.
- **Rerunning setup.** `localai-train-setup` always points the venv at the current `training.python` and keeps installed packages. It stops if the venv was made with another Python minor version: move the venv aside and run it again. `lora` clones `sd-scripts` if missing, then installs `localai-requirements-lora.txt` and the `sd-scripts` requirements in one step.
- **Changing the package lists.** Edit `localai-requirements-{llm,lora}.txt`, rebuild, then run `localai-train-setup` again.

The module defaults fit any machine: a CPU build of llama.cpp, no PRIME offload, no extra ComfyUI flags, everything under `~/AI`. Unison's values live in `modules/hosts/Unison/home.nix`. Another host imports `localAi` (or one of its parts) and sets only what differs:

```nix
denix.localai = {
  cudaArch = "8.6";                      # default null
  llama.cudaSupport = true;              # default false
  # usePrimeOffload = true;              # laptops with hybrid graphics
  # llama.personaDir = "/path/to/personas";
  # comfyui.outputDir = "/data/ComfyUI/output";
  # comfyui.extraArgs = [ "--lowvram" ];
  # training.dataDir = "/data/train";
  # training.hfCache = "/data/hf";
  # training.python = pkgs.python312;
};
```

### Formatting and flake checks

Use **2-space indentation everywhere** (spaces, no hard tabs) — enforced across editors by `.editorconfig` and across all `.nix` files by `pkgs.nixfmt-tree`:

```bash
# format all .nix files in place
nix fmt

# check formatting without modifying files
nix fmt -- --ci

# evaluate every host, home configuration, and package without building
nix flake check --no-build
```

### First rebuild pulling Hermes (before `core`'s `nix.settings` is active)

```bash
nixos-rebuild switch --sudo --flake .#Unison \
  --option extra-substituters https://hermes-agent.cachix.org \
  --option extra-trusted-public-keys hermes-agent.cachix.org-1:jN3pjR50Mxi4SESKC/FIMNM6/LCosvPk2VUwzVvebzU=
```

### First rebuild on Unison (stock installer)

As `rebb` (hostname still `nixos`, no git/flakes yet):

```bash
nix --extra-experimental-features 'nix-command flakes' run nixpkgs#curl -- \
  -fsSL https://raw.githubusercontent.com/RebbelPigman/Denix/main/scripts/bootstrap-unison.sh \
  -o /tmp/bootstrap-unison.sh
bash /tmp/bootstrap-unison.sh
```

---

## Adding a host or feature module

### Adding a host

1. Copy `modules/hosts/Default/` to `modules/hosts/<Name>/` and rename all exported attrs (`nixosConfigurations.<Name>`, `nixosModules.<name>Configuration`, `nixosModules.<name>Hardware`, unique `homeModules.<name>Home`).
2. Wrap a real `nixos-generate-config` output inside `flake.nixosModules.<name>Hardware`.
3. In `configuration.nix`, import hardware + `myHomeManager` + one base stack (see below), and set `networking.hostName = "<Name>"` to match the flake attr.
4. In `home.nix`, import user modules (`catfish`, plus `tela` on niri, `agentgarden` only if `linger = true`), set `home.stateVersion`, and if importing `lanSshClient`, add a `programs.ssh.settings."github.com"` block.
5. `git add` the new files, then `nixos-rebuild switch --sudo --flake .#<Name>`.

Suggested stacks (do not also import `core` when importing `desk` or `office`, and never import `sway` directly):

- **Niri workstation:** `workstation` + `desk` + `niri` (+ optional `game`). Home: `catfish` + `tela`.
- **Sway workstation:** `workstation` + `desk` (+ optional `game`; sway arrives via `desk → core`). Home: `catfish` + `tela`.
- **Minimal sway host:** `core` directly (brings sway).
- **Plasma workstation:** `workstation` + `office` (brings `plasma → desk → core → sway` + `karousel` + Plasma rice via `sharedModules`). Home: `catfish` only.

### Adding a feature module

1. Create `modules/features/system-programs/<name>.nix`, `modules/features/system-setups/<name>.nix`, or `modules/features/user/<name>.nix`.
2. Export `flake.nixosModules.<name>` or `flake.homeModules.<name>` as a complete Nix expression.
3. `git add` it and import it from the target host (prefer host `imports` over `home-manager.sharedModules` unless every user on every Plasma host should receive it).

---

## Caveats

- **Default host is a template.** `defaultHardware` sets a placeholder root filesystem (`/dev/disk/by-label/nixos`) so `nix flake check` evaluates cleanly; always replace it with real `nixos-generate-config` output before installing.
- **Hermes linger & revision.** Hosts running `homeModules.agentgarden`, or `hermes` with `services.hermes-agent.enable = true`, must set `users.users.<name>.linger = true`. `denix-rebuild` evaluates upstream Hermes HEAD, whereas plain `nixos-rebuild` and the Sunday timer use `flake.lock` (so Sunday's switch can roll Hermes back to the locked rev).
- **Garbage collection.** There is no `nix.gc`; GC runs only via `denix-gc` on each core host's Sunday timer (or manually).
- **Evaluation sees git.** Untracked files under `modules/` are invisible to `import-tree`.

---

## Where to edit

| You want to change | Edit |
| --- | --- |
| Shared Catppuccin Mocha palette (`colors`/`raw`) and font families (`BlexMono` / `Sarasa`) | `modules/features/system-setups/theme.nix` |
| Shared CLI, fonts, ly, nix settings, `denix.*` options, TZ/locale/user defaults | `modules/features/system-setups/core.nix` |
| Shared EFI workstation defaults (systemd-boot, kernel, linger, BT, PipeWire, printing, power) | `modules/features/system-setups/workstation.nix` |
| Home Manager `denix.flakePath` option | `modules/features/user/denix.nix` |
| File manager / MIME / desktop GUI apps | `modules/features/system-setups/desk.nix` |
| Steam / Heroic / Proton-GE / Prism | `modules/features/system-setups/game.nix` |
| Vesktop (Discord) / Proton Mail / Nheko | `modules/features/system-setups/coms.nix` |
| llama.cpp pin + local chat launchers | `modules/features/user/llama-cpp.nix` |
| ComfyUI wrappers, flags, and service | `modules/features/user/comfyui.nix` |
| LoRA training wrappers / package lists | `modules/features/user/training.nix`, `localai-requirements-{llm,lora}.txt` |
| GPU lock, metered-window check, wheel libraries, CUDA arch option | `modules/features/user/localai-options.nix` |
| Unison's local-AI values | `denix.localai` in `modules/hosts/Unison/home.nix` |
| Waydroid | `modules/features/system-programs/waydroid.nix` |
| Niri binds, outputs, window rules | `modules/features/system-programs/niri.nix` |
| Sway binds, outputs, window rules, mako, swaylock | `modules/features/system-programs/sway.nix` |
| Fuzzel launcher (shared by niri + sway) | `modules/features/system-programs/fuzzel.nix` |
| Noctalia v5 bar / widgets / config | `modules/features/system-programs/noctalia.toml`, `noctalia.nix` |
| Plasma look, shortcuts, KWin rules | `modules/features/system-setups/plasma.nix` |
| Karousel gaps / shortcuts | `modules/features/user/karousel.nix` |
| Office / TeX / Krita | `modules/features/system-setups/office.nix` |
| Matrix homeserver, its secrets and backups | `modules/features/system-setups/matrix-synapse.nix` |
| Tailscale on Aurelius / Acetus (tailnet membership, login prompt) | `modules/features/system-setups/tailscale.nix` |
| `nix-ld` dynamic linker | `modules/features/system-setups/nix-ld.nix` |
| SSH server, mDNS, authorized keys, interactive SSH fish handoff | `modules/features/system-setups/lan-ssh.nix` |
| Google Drive (`rclone bisync`) local HDD mirror + timer | `modules/features/system-setups/gdrive.nix` |
| NFSv4 LAN share server (`lanShare`) & client automounts (`lanShareClient`) | `modules/features/system-setups/lan-share.nix` |
| On-demand remote desktop Aurelius → Unison (`remoteDesk` / `remoteDeskClient`) | `modules/features/system-setups/remote-desk.nix` |
| Nix binary cache Unison → Aurelius (`nixCache` / `nixCacheClient`) | `modules/features/system-setups/nix-cache.nix` |
| `denix-rebuild` | `modules/features/system-setups/hermes-rebuild.nix` |
| Sunday switch + `denix-gc` | `modules/features/system-setups/denix-weekly-switch.nix` |
| VirtualBox / Windows 11 Pro VM | `modules/features/system-setups/windows.nix` |
| Unison stock-installer bootstrap | `scripts/bootstrap-unison.sh` |
| Shared fish + kitty + nvim + visidata | `modules/features/user/catfish.nix` |
| GTK/Qt icons & qt6ct on niri | `modules/features/user/tela.nix` |
| Hermes base: provider, model, fallbacks, `denix.hermes.*` options | `modules/features/user/hermes.nix` |
| Agent Garden Hermes layer / proxy / dashboard / approvals | `modules/features/user/agentgarden.nix` |
| Hermes skin / dashboard theme | `modules/features/user/hermes-catppuccin/` |
| Claude Code / Antigravity CLI | `modules/features/user/agents.nix` |
| Cursor IDE / extensions / settings | `modules/features/user/cursor.nix` |
| JupyterLab + qute-app launcher | `modules/features/user/jupyter.nix` |
| Quarto CLI, `~/Quarto` starter, Quarto theme | `modules/features/user/quarto.nix` |
| qutebrowser, `qute-app`, Greasemonkey page themes | `modules/features/system-programs/qutebrowser.nix`, `qutebrowser-userstyles.py` |
| Kitty cursor theme | `modules/features/system-programs/kitty-cursor.nix` |
| Terminal/CLI program themes (`kitty`, `bat`, `atuin`, `btop`, `zellij`, `fastfetch`, `fzf`, `yazi` + `vim`/`mpv`/`imv`) | `modules/features/system-programs/<name>.nix` |
| SSH client hosts, Aurelius → Unison dashboard tunnel | `modules/features/user/lan-ssh-client.nix` |
| Unison `code-epsilon` Remote Control server, `garden-service-watch` timer | `modules/features/user/garden-watch.nix` |
| Bootloader, users, hostname, linger, hardware, per-host SSH | `modules/hosts/<Host>/{configuration,hardware-configuration,home}.nix` |

