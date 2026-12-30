# Denix Agent Instructions

Repo: `~/Dropbox/AgentGarden/Projects/Denix` (`github.com/RebbelPigman/Denix`). `~/Nixos` is retired — never reference it.
Architecture, module map, host imports, and human setup/usage: see `README.md`.
Deep per-subsystem pitfalls (Sway/Niri wraps, Hermes, local AI, VirtualBox, theming, SSH, Acetus/Default): see `docs/pitfalls.md`.

## Scope & Hard Rules

- Edit files under `~/Dropbox/AgentGarden/Projects/Denix` only. Never edit `.git/`, `flake.lock` (unless the user explicitly names it), `result*` symlinks, `/etc`, or `~/Hermes` secrets.
- No secrets, license keys, private keys, or dashboard tokens in files, commits, or output.
- Verify nixpkgs attribute names with `nix eval` against `.#nixosConfigurations.Unison.pkgs` before writing a package; never invent fetches when an attr is missing (`antigravity-cli` = `agy`, `code-cursor` = `cursor`).
- Use **2-space indentation** (no tabs), run `nix fmt` after `.nix` edits, and run `nix flake check --no-build` to catch eval issues across all hosts.
- Update `README.md` in the same turn when adding, moving, or retiring modules/hosts, and grep `README.md` for removed paths afterward.

## Host Map & Targeting

- `hostnamectl --static` is the sitting machine, not the target host. Edit or activate a feature only on the host the user named (ask if unnamed).
- Flake attrs: `Aurelius` → `Aurelius`, `Unison` → `Unison`, `Acetus` → `Acetus`, `default` → `Default` (template only, never rebuild locally).
- Never run `nixos-rebuild --flake ~/Dropbox/AgentGarden/Projects/Denix#ATTR` locally when `hostname != ATTR`.

## Workflow & Phrase Gates

Do not ask permission for workflow steps (sync, `git rebase`, `git reset`, edit, `nix fmt`, `nix flake check`, `test`, `boot`, `commit`, `switch`). Only `git push` is phrase-gated (per-turn — a prior turn's gate does not carry over). Stop immediately if the user says pause/stop.

1. **Sync & inspect (always allowed):**
   - Fetch/pull with `GIT_SSH_COMMAND='ssh -F ~/.ssh/config -o BatchMode=yes -o IdentitiesOnly=yes'` (`git fetch`, `git pull --ff-only`, or `git rebase` / `git reset` when reconciling local commits). Plain git fails OpenSSH's owner check on the nobody-owned nix-store `ssh_config` include.
   - Read `README.md`, then only the host/module files needed. Grep `modules/` before creating anything new.
   - Do not refuse `test`/`boot` over uncommitted Denix hunks, but restore unintended deletions from `HEAD` before testing and leave unrelated hunks unstaged when committing.
2. **Edit & `test` (always allowed on a Denix edit):**
   - `git add` every new `.nix` file (`import-tree` ignores untracked files; use `git mv` or stage deletions alongside moves so attrs are not defined twice).
   - Never pass `--sudo` to `nixos-rebuild` (it wraps activation as `sudo env` and prompts for a password). Always use outer `/run/wrappers/bin/sudo -n` on `/run/current-system/sw/bin/nixos-rebuild` from `/tmp`.
   - Loop `test` up to **5** attempts until clean, then stop and report the last error. A wrapper `nix build` is not a host `test`.
   - Remote hosts: run over SSH (`ssh -F $HOME/.ssh/config -o BatchMode=yes -o IdentitiesOnly=yes HOST 'cd /tmp && /run/wrappers/bin/sudo -n /run/current-system/sw/bin/nixos-rebuild test --flake ~/Dropbox/AgentGarden/Projects/Denix#ATTR'`). Confirm `test -f` and `git ls-files` remotely first (`scp -F ~/.ssh/config` if Dropbox lagged). If offline, prove with `nix eval` and stop.
3. **`boot` & commit (automatic after `test` succeeds and goal is achieved):**
   - Run `nixos-rebuild boot` on the target host, then commit only the goal's paths (one commit per change). Do not wait for a "set changes" phrase (none exists; if spoken, report status and wait).
   - **Permanent / lock it in** = commit dirty goal files + `boot` (not `switch`, not `push`).
   - After `test` + `boot`, the change is already live (`test` activated it and `boot` locked it in for the next boot) — only ask the user to reboot when a kernel, kernel module, or boot-param change actually requires one (`reboot` is outside NOPASSWD sudo).
4. **`switch` (no permission prompt needed when requested/needed):**
   - Runs on the Sunday 20:00 SAST `denix-weekly-switch` timer or whenever switching the running system is part of the task (**update** means `nixos-rebuild switch`, **not** `nix flake update`). Routine edits still use `test` → `boot` → `commit`.
5. **`git push` (gated — the only step requiring explicit user permission):**
   - Only when the user directly asks to **push** *this turn*.
   - Always push with `GIT_SSH_COMMAND='ssh -F ~/.ssh/config -o BatchMode=yes -o IdentitiesOnly=yes'` (never plain `git push`, never `--force`) and verify `git ls-remote origin refs/heads/<branch>` matches `HEAD`. Unpushed commits wait for the daily push.
6. **Off:** `git push --force`, and `sudo` outside `nixos-rebuild` / `denix-gc` / `nix-collect-garbage --delete-older-than 30d`. `git rebase` and `git reset` are allowed without gating.

## Module Conventions

- Keep a program and all its config (package, theme, MIME, binds, wrapper, helper openers) in one file. Create a dedicated `.nix` only when the config would bloat the parent; keep few-line theme pins and bare packages in the parent. No `mkEnableOption`, no theme-only siblings, no `catppuccin/nix`.
- Prefer `flake.nixosModules.*`; use `flake.homeModules.*` only when NixOS cannot configure it or the user asks for HM.
- Respect transitive import chains (see `README.md § Module dependency chains`): never double-import (`office → plasma → desk → core → sway`; `agents → hermes`; `cursor → agents`; `agentgarden → agents + gardendecider`; `localAi → llamaCpp + comfyui + training → localAiOptions`; `hermes` and `agents` are keyed so `cursor` + `agentgarden` may share them) and never subdivide a stack into optional siblings.
- Local AI: import `localAi` only from a host `home.nix`, never from `agents`, `agentgarden`, or `sharedModules`. Its parts are keyed and enabled by import (no enable flags). Keep hardware and Garden values (`cudaArch`, `usePrimeOffload`, `cudaSupport`, `personaDir`, ComfyUI `extraArgs`, `/mnt/hdd` paths) in the host's `denix.localai` block. Module defaults stay neutral: no CUDA arch, no PRIME offload, no extra args, everything under `~/AI`.
- Local AI installs: put `--only-binary torch --only-binary torchvision` on every `uv pip install`/`sync` in `training.nix`. Run `selectTool` before `meteredWindow`, so the tool name stays `$1` and `--anytime` works anywhere after it.
- Every wrapper that uses the GPU takes `localAiShell.gpuLock`; every wrapper that downloads takes `localAiShell.meteredWindow`. Never autostart ComfyUI or training, and never download from activation.
- Do not change the llama.cpp derivation unless asked (override args, `cmakeFlags` order, pin): any drift costs a ~2 h CUDA build. Compare its `drvPath` before and after editing `llama-cpp.nix`.
- Hermes: only `hermes.nix` may import `inputs.hermes-agent.homeManagerModules.default`. Generic Hermes config goes in `hermes.nix`, Garden-only config in `agentgarden.nix`. The on/off switch is upstream `services.hermes-agent.enable` (default false; `agents`/`cursor` hosts must stay free of Hermes packages and units without it).
- Set Hermes through `denix.hermes.*` (`home`, `provider`, `model`, `baseUrl`, `fallbackProviders`, `extraSettings`). Override the package only through `services.hermes-agent.package` (the module sets it with `mkDefault`); leave `programs.hermes-agent.package` unset so the CLI follows it. Never define `services.hermes-agent.settings` outside `hermes.nix`, and never use `lib.mkDefault`/`mkForce` inside it (upstream writes `_type: override` into `config.yaml`). Always emit `model.base_url`, even as null.
- Non-Garden Hermes host: import `hermes` or `agents` (not `agentgarden`), set `services.hermes-agent.enable = true` plus `denix.hermes.provider`/`model`, set `users.users.<name>.linger = true`, and keep the Hermes cachix from `core` (first rebuild passes it on the CLI).
- Keep Plasma and Niri user themes separate (`office`/`plasma`/`karousel` off niri hosts; `tela` off Plasma hosts and off `sharedModules`). Never put `tela`, `agentgarden`, `agents`, `hermes`, or `catfish` on `home-manager.sharedModules`.
- `core` defaults meant to be overridden use `lib.mkDefault` (not `mkForce`). `home-manager.useGlobalPkgs = true` and `core` sets `allowUnfree`: never re-import `nixpkgs` or set `nixpkgs.config` in HM modules; use `pkgs.stdenv.hostPlatform.system` (not `pkgs.system`).
- `core` turns on ly autologin. Every desktop session must lock itself at start through `packages.lockAfterStart` (sway `exec`, niri `spawn-at-startup`, Plasma autostart entry); a new desktop without it boots unlocked. Keep lock grace at 0 (`kscreenlockerrc.Daemon.LockGrace`); never add `--grace`-style delays.
- Matrix: never change `server_name` or the PostgreSQL major version in `matrix-synapse.nix` on a live server; every ID holds the name, and a new major cannot open the old cluster. `/mnt/hdd` belongs to the user, so tmpfiles refuses children owned by a service: create them from a root oneshot.
- Keep `features/` split as `system-programs/`, `system-setups/`, and `user/` — never split into wrapped/unwrapped directories. Move `./` siblings alongside their `.nix` file.

## Status & Verification

- A status question ("is host current?") is **not** a rebuild or update. Report three facts separately: (1) git (`HEAD...origin/main` + `status`), (2) closure (`nix eval --raw --no-write-lock-file ~/Dropbox/AgentGarden/Projects/Denix#nixosConfigurations.ATTR.config.system.build.toplevel.outPath` vs `/run/current-system` vs `/nix/var/nix/profiles/system`), (3) booted (`/run/booted-system`).
- Unit exit 0 alone does not prove an edit landed; verify `readlink -f /run/current-system` matches eval toplevel plus the live artifact (config key, desktop file, or executable path). Do not `boot` on a non-zero exit even if activation landed.
- Never exec GUI binaries over SSH as a check, and never start `limpmode-on`/`limpmode-off` to verify timers (they restart Hermes).
- Answer yes/no and membership/theme/bind questions from `modules/` directly (not README bullets) with Yes/No first.
