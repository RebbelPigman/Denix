# Denix Subsystem Pitfalls & Operational Notes

Detailed gotchas referenced from [AGENTS.md](../AGENTS.md). Keep [AGENTS.md](../AGENTS.md) concise; add deep module-specific failure modes here.

## Git, Dropbox, `import-tree`, & Remote Rebuilds

- **OpenSSH nobody-owned include:** System `ssh_config` includes a nix-store file owned by `nobody`, which OpenSSH rejects. Always pass `-F $HOME/.ssh/config` (never store a literal `~` inside a shell variable assignment — tilde does not expand there) and `GIT_SSH_COMMAND='ssh -F ~/.ssh/config -o BatchMode=yes -o IdentitiesOnly=yes'`.
- **NOPASSWD sudo:** `lanSsh` / `hermesRebuild` allow NOPASSWD only for `/run/current-system/sw/bin/nixos-rebuild`, `/run/current-system/sw/bin/denix-gc`, and `/run/current-system/sw/bin/nix-collect-garbage --delete-older-than 30d` via setuid `/run/wrappers/bin/sudo` (store `sudo` is not setuid). `sudo -n -l` still prompts when wheel requires a password and is not proof NOPASSWD is missing. Do not pass `-d` to `denix-gc`.
- **Do not race rebuilds:** Never start a second `nixos-rebuild` while one is running. Note `pgrep -af nixos-rebuild` matches the probe shell itself; match the binary.
- **`import-tree` index visibility:** Untracked files fail with `Path '...' does not exist in Git repository`; check `git ls-files`. Removing a file from the worktree without `git rm` leaves it visible in the index; moving without staging the deletion defines the attr twice.
- **Dropbox sync lag on remote hosts:** Before a remote `test`, check `test -f` and `git ls-files` over SSH (never prefix with `dropbox status`, which can block). If a file is missing after one re-probe, or if `test` activates the previous store path, `scp -F ~/.ssh/config` the tracked file and re-test. Remember Nix `${...}` leaves `}` in source when grepping.
- **Offline remote host:** Retry mDNS/SSH once; if still unreachable, stop (do not invent LAN IPs or test its attr locally). Verify via `nix eval` on `.#nixosConfigurations.ATTR.config` (and check the sitting host's `.ssh/config` text when editing `lanSshClient`).
- **Foreign dirty trees outside Denix:** Never `test`/`boot`/`switch` a Dropbox worktree outside Denix with foreign uncommitted edits; clone the pushed commit to `/tmp/denix-boot` on the target host instead.
- **System profile lock:** Do not run `nix-env --list-generations` on `/nix/var/nix/profiles/system` (root-only lock); read `system` → `system-N-link` symlinks directly. The nixpkgs short rev is the last dotted component of `<hash>-nixos-system-<Host>-<version>.<rev>`.
- **Weekly timer vs `denix-rebuild`:** `denix-weekly-switch` must keep `GIT_SSH_COMMAND` and `-F /home/rebb/.ssh/config` on local pull, outer SSH, and remote pull, using `/run/wrappers/bin/sudo -n`. Unlike `denix-rebuild`, the weekly timer does not pass `--override-input hermes-agent`.

## Host-Specific Rules

- **Acetus:** Basics host (`core` + `acetusHardware` + `myHomeManager` + `lanSsh`; `acetusHome` imports `lanSshClient` only). Do not import `sway`, `desk`, `game`, `office`, `workstation`, or `niri` unless named. Keep legacy GRUB on `/dev/sda` (no `/boot` vfat, do not convert to `systemd-boot`), `stateVersion` `25.11`, and `nvidia`/`nouveau` blacklisted in `acetusHardware` (do not copy Unison's PRIME block). Drop `users.users.rebb.packages` from basics hosts.
- **Default:** Template host (`hostname = "default"`, flake attr `Default`). `defaultHardware` must keep `nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux"` so `nix flake check` evaluates. Never invent filesystems or run `nixos-rebuild test #Default` on Unison or Aurelius.
- **Unison:** Office/Plasma host (`office → plasma → desk → core → sway`). Never also import `core` or `sway`, and never start `plasmashell`/`kwin`/`kglobalacceld` under Sway.
- **Nvidia deactivation on a named host:** Put `boot.blacklistedKernelModules` plus `boot.extraModprobeConfig` (`blacklist` + `install <mod> /bin/false`) for `nouveau`, `nvidia`, `nvidia_drm`, `nvidia_modeset`, `nvidia_uvm` in that host's hardware module only. Do not set `hardware.nvidia.*` or `videoDrivers = [ "nvidia" ]`, and never blacklist `i915`.
- **Retiring a host:** `git rm -r` its host dir, remove its hostname arm from every `/etc/hostname` case script (`denix-rebuild`, `denix-weekly-switch`), and update `README.md`.
- **Wrong host edited:** Remove the mistaken import, add it to the named host, and re-`test` the wrong host so its running generation drops the feature.
- **Post-`boot` vs post-`test`:** After `test` only, reboot rolls back; after `boot`, reboot enters the new generation (`/nix/var/nix/profiles/system` updates while `/run/current-system` stays on the test generation until reboot or `switch`).

## Systemd, `NoNewPrivileges`, & Activation

- **Hermes gateway `NoNewPrivileges`:** Direct `sudo` from the Hermes gateway fails. Run phrase-gated rebuilds via `/run/current-system/sw/bin/systemd-run --user --wait --collect --pipe --working-directory=/tmp /run/wrappers/bin/sudo -n /run/current-system/sw/bin/nixos-rebuild ...` (both binaries must be absolute paths; the transient unit has no `PATH`). Check `journalctl --user -u <unit>`, `switch-to-configuration`, and `home-manager-rebb` afterward.
- **`systemd.services.<name>.environment.PATH`:** Already defined by the NixOS systemd module; a second definition breaks eval. Set `PATH` inside the unit's script instead.
- **`home.activation` repo pulls:** Use `config.lib.dag.entryAfter [ "writeBoundary" ]`, HTTPS URL, and `${pkgs.git}/bin/git` (activation lacks the SSH config skip). Clone if missing, `git pull --ff-only` if origin matches, leave other checkouts alone. Do not wrap in HM `run` (non-zero aborts activation); use `if ! git ...; then echo ... >&2; fi`.
- **`pkgs.writers.writePython3Bin`:** Runs `flake8` when `doCheck = true` (E302/E501 fail builds). Satisfy flake8 or set `doCheck = false`.

## Sway, Niri, Plasma, & Desktop Sessions

- **Wrapping Sway (`sway.nix`):** Use `inputs.wrapper-modules.lib.wrapPackage { inherit pkgs; package = pkgs.sway; flags."--config" = swayConfig; }` with `passthru.providedSessions = [ "sway" ]` (omitting `providedSessions` breaks `sessionPackages` toplevel eval). There is no `wrappers.sway` and no `appendFlags`. Because `wrapPackage` does not expose `pkgs.sway`'s override args, `programs.sway`'s `extraSessionCommands`/`extraOptions` silently no-op — inspect the realized `bin/sway` for `dbus-run-session` and theme exports before testing.
- **Sway layout & lid switch:** Every named `workspace $ws*` block needs `workspace_layout` on the line after it; the last one also sets the default for new workspaces. Verify with `rg workspace_layout $(readlink -f /etc/sway/config)` (not `swaymsg` under KDE). Lid-close ignore uses `systemd-inhibit --what=handle-lid-switch` inside Sway only (do not set global `HandleLidSwitch=ignore` on Unison). `swaymsg exit` kills Wayland clients but leaves `WantedBy=default.target` Hermes units running.
- **Sway chrome & host apps:** Fuzzel, mako, and the waybar Dropbox mark are baked in `sway.nix` perSystem (`--config`), opaque `#1e1e23`, `#cba6f7` 2px, radius 0. Host apps inside the session belong in the baked sway config, not a GTK reparent wrapper.
- **Plasma 6 & `ly`:** Plasma 6 is Wayland (`startplasma-wayland`). `programs.xwayland.enable` is forced true by nixpkgs for Steam/X11 clients — do not `mkForce` it off. Keep `ly` at `x11Support = false` with an empty `xsessions` dir so `plasmax11.desktop` is hidden. Karousel is Plasma-only; if folded into `plasma.nix`, do not duplicate the `plasma-manager` import.
- **Niri & Noctalia:**
  - Noctalia IPC binds in `niri.nix` must call `lib.getExe` of `packages.myNoctalia` + `ipc call ...` (never `nix run nixpkgs#noctalia-shell`). Check modifier spelling (`Alt`, not `ALt`) and `%` suffixes on column widths.
  - Niri window-rule `opacity` looks opaque on focus unless `draw-border-with-background = false` is set on the opacity rule. `NIRI_CONFIG` in process environ does not update on live reload; verify loaded config via `journalctl --user -u niri.service` (`loaded config from`) and grep that `.kdl`.
  - When editing `app-id` regexes containing `\\.` in `niri.nix`, watch for backslash escape drift in patch tools.
- **Default file manager:** Nautilus (`nautilus` in `desk.nix`, MIME `org.gnome.Nautilus.desktop`, binds/rules in `niri.nix` and `sway.nix`). Keep all three in sync (niri hosts still list sway in `ly`). Leave Plasma kwinrules/dolphin in `plasma.nix` unless Plasma is named.
- **Catfish & login shell:** Do not wrap `catfish` or import it from compositors (it owns `home.activation.pullNvim`, fish, kitty, visidata; double-attach breaks rebuilds and Acetus/Default should not inherit it). `catfish` only sets kitty's shell to fish; SSH/login shell is NixOS passwd (`programs.fish.enable = true` + `users.users.rebb.shell = pkgs.fish`, verified via `getent passwd rebb`, though `lanSsh` currently keeps bash login + interactive SSH fish handoff).

## Theming & CLI Programs

- **Noctalia templates vs Nix bakes:** Active Noctalia templates rewrite niri, gtk, qt, and fuzzel after activation; keep the kitty template disabled. `tela` points qt6ct/qt5ct at Noctalia's palette without writing `colors/noctalia.conf`. Niri and lean Sway use `adw-gtk3-dark`; Plasma uses `Breeze`.
- **Kitty:** System default is `environment.etc."xdg/kitty/kitty.conf"` (`lib.mkDefault`) in `kitty.nix` — include `Catppuccin-Mocha.conf` followed by `tab_bar_background none` (otherwise crust `#11111b` strip returns when 2+ tabs open). Do not wrap `kitty` or re-add a Noctalia include; `catfish` overrides it via `~/.config/kitty/kitty.conf` (adding `shell fish`).
- **Fastfetch 2.68+:** A loaded `config.jsonc` replaces the entire module list (colors-only prints logo with no text; unknown keys exit 221). Always keep `modules` in `fastfetch.nix` and validate with `fastfetch -c` before `test`.
- **Atuin:** Never use `programs.atuin.themes` (nixpkgs calls non-builtin `builtins.mapAttrs'`). Write `environment.etc."atuin/themes/<name>.toml"` and set `programs.atuin.settings.theme.name`.
- **Btop / Swaylock:** Neither reads `XDG_CONFIG_DIRS` / `/etc`; wrap both with explicit `--config` (and `--themes-dir` for `btop`). `pam.services.swaylock` comes from `programs.sway.enable`.
- **Vim / Yazi / Visidata:** Customize vim with `pkgs.vim-full.customize` (not `vim_configurable`). `programs.yazi.settings` is keyed by TOML filename (`settings.yazi.opener`, not `settings.opener`; `open` → `myQutebrowser`, `play` → `mpv`). Visidata 3.4 colors in `.visidatarc` use `0-255` color indices, not `#rrggbb`.
- **Desktop launcher renames:** Use `lib.hiPrio` + `runCommand` rewriting only `^Name=` (keep `Exec` and `StartupWMClass` so window rules still match; see `vesktop` → `Discord` in `game.nix`). Nix `''` strings do not escape backslashes — use one backslash per `sed` escape.
- **`fetchPypi` / `fetchurl`:** `fetchPypi` with `format = "wheel"` 404s on legacy paths — use `fetchurl` with the `files.pythonhosted.org` URL. `fetchurl` `name` cannot contain spaces (e.g. `name = "catppuccin-mocha.tmTheme"` while keeping `programs.bat.settings.theme = "Catppuccin Mocha"`).

## Hermes Agent, Dashboard, & Local Ports

- **Ports:** `:8642` = API server (`API_SERVER_KEY` in `~/Hermes/secrets.env`), `:8645` = `hermes-proxy` (xAI proxy, NOT a chat UI), `:9119` = Web Dashboard (Unison `127.0.0.1:9119` only; Aurelius reaches it via `homeModules.hermesRemoteWebui` / `hermes-webui-tunnel`). Verify tunnel with `systemctl --user is-active hermes-webui-tunnel` and HTTP status code only (`curl -o /dev/null -w '%{http_code}'`), never by printing HTML/tokens.
- **Config layers:** `services.hermes-agent.settings` deep-merges into root `~/Hermes/config.yaml` (`.managed` — `hermes config set` refuses every key). Profile configs (`~/Hermes/profiles/<name>/config.yaml`) are separate files (`HERMES_MANAGED_DIR` handles `agent.reasoning_overrides`). Seed CLI skins and dashboard themes into `profiles/*/{skins,dashboard-themes}` during `home.activation`; do not bulk-rewrite profile YAML.
- **Activation bounce & packages:** HM activation can restart `hermes-agent.service` via `reloadSystemd`; check the `hm-activate` journal and `ActiveEnterTimestamp` and tell Rebb if the gateway bounced (do not restart it yourself). Do not `patches` the outer hermes package (`denix-rebuild` tracks upstream HEAD). `ffmpeg`/`node`/`ripgrep` "install out of sync" warnings come from the sealed package's PM store, not unit `PATH`. `DISCORD_ALLOW_MENTION_ROLES` only allows outbound role pings, not inbound wake-ups.
- **Do not merge:** `homeModules.agentgarden`, `nixosModules.hermesRebuild`, and `hermes-catppuccin/` stay distinct (`hermesRebuild` is NixOS-level on Unison only). User units for Hermes/limp-mode stay inside `homeModules.agentgarden`, not a sibling module.

## SSH, Keyrings, & Secrets

- **`lanSsh` vs `lanSshClient`:** `lanSsh` is server-side (`sshd`, Avahi, authorized keys); `lanSshClient` manages `~/.ssh/config` client `Host` blocks. Each host importing `lanSshClient` must keep its own `programs.ssh.settings."github.com"` `IdentityFile` (`~/.ssh/id_ed25519_github` on Unison, `~/.ssh/GH` on Aurelius). Never invent a public key or `github.com` `IdentityFile` for a host whose key does not exist yet.
- **Keyrings:** Sway/Niri use `gnome-keyring` from `core` (unlocked because `ly` includes `login` PAM). Do not import `plasma` just for KWallet — wallet-only is `kdePackages.kwallet` + `security.pam.services.login.kwallet`, with `gnome-keyring` disabled so both do not claim `org.freedesktop.secrets`.

## VirtualBox / Windows VM, Waydroid, Game, Jupyter, & Grok Bot

- **`windows.nix` (Aurelius only, unimported by default):** Kernel 7.2 still defaults `kvm.enable_virt_at_load=Y` (nixpkgs only overrides `< 6.16`), so the module sets it explicitly; both this param and `boot.extraModulePackages` require a **reboot** (`modprobe` missing-module errors during `test` are expected). Enable USB 2/3 via `virtualisation.virtualbox.host.enableExtensionPack` (PUEL; `core` sets `allowUnfree`). Always time out `VBoxManage` calls (`showvminfo` deadlocks while a guest runs via `VBoxSVC` — never kill `VirtualBoxVM`/`VBoxSVC`). Copy `/sys/firmware/acpi/tables/MSDM` as root to a mode-600 file readable by the VM user for `CustomTable0`; never print the table or keys. Do not shrink guest RAM if the host is idle while the guest runs.
- **`waydroid.nix` & `game.nix`:** `waydroid` is imported only where `/var/lib/waydroid/images` exists (Aurelius) — do not fold back into `game`. `game` owns `services.pipewire.alsa.support32Bit`; keep Steam dedicated-server firewall closed.
- **Jupyter & Chromium:** Never start `jupyter-lab` or import a kernel just to inspect config (kernel startup hangs).
- **Grok Bot:** No free window background color (`~/.grokbot/settings.json` `themePreference` is `system`/`light`/`dark`, chrome is `neutral/2`); Niri opacity cannot recolor Electron paint.
