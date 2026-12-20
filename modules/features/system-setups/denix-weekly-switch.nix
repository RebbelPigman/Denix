{ ... }: {
  # Sunday 20:00 (host TZ, SAST) rebuild-switch of this host only, then denix-gc.
  # core imports this, so every core host runs its own timer. No SSH fan-out.
  # Hermes cron cannot run this: 3-minute interrupt.
  flake.nixosModules.denixWeeklySwitch =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      flake = config.denix.flakePath;

      # Store paths older than 30 days, then rewrite boot entries from the
      # current system profile so the old menu entries go too.
      denixGc = pkgs.writeShellApplication {
        name = "denix-gc";
        runtimeInputs = [
          pkgs.coreutils
          pkgs.nix
          pkgs.systemd
        ];
        text = ''
          if [ "$(id -u)" -ne 0 ]; then
            echo "denix-gc must run as root: sudo /run/current-system/sw/bin/denix-gc" >&2
            exit 1
          fi
          nix-collect-garbage --delete-older-than 30d
          switch=/nix/var/nix/profiles/system/bin/switch-to-configuration
          if [ ! -x "$switch" ]; then
            echo "denix-gc: missing $switch" >&2
            exit 1
          fi
          export NIXOS_INSTALL_BOOTLOADER=0
          systemd-run \
            -E LOCALE_ARCHIVE \
            -E NIXOS_INSTALL_BOOTLOADER \
            --collect \
            --no-ask-password \
            --pipe \
            --wait \
            --service-type=exec \
            --unit="denix-gc-boot-$$" \
            "$switch" boot
        '';
      };

      script = pkgs.writeShellApplication {
        name = "denix-weekly-switch";
        runtimeInputs = [
          pkgs.coreutils
          pkgs.git
          pkgs.openssh
          pkgs.util-linux
        ];
        text = ''
          set -euo pipefail
          export PATH="/run/wrappers/bin:/run/current-system/sw/bin:$PATH"
          flake=${lib.escapeShellArg flake}

          log() { printf '%s %s\n' "$(date -Iseconds)" "$*"; }

          if [ "$(id -u)" -ne 0 ]; then
            log "must run as root (systemd timer)"
            exit 1
          fi

          cd /tmp
          host=$(tr -d '[:space:]' </etc/hostname)
          log "start host=$host"

          case "$host" in
            default) attr=Default ;;
            *) attr=$host ;;
          esac

          if [ ! -d "$flake/.git" ]; then
            log "skip: no Denix checkout at $flake"
            exit 0
          fi

          # Pull as the checkout owner. System ssh_config Includes a nix-store
          # file owned by nobody; OpenSSH rejects it. -F skips that include.
          owner=$(stat -c %U "$flake")
          owner_home=$(getent passwd "$owner" | cut -d: -f6)
          git_ssh="ssh -F $owner_home/.ssh/config -o BatchMode=yes -o IdentitiesOnly=yes"
          log "git pull --ff-only as $owner"
          if ! runuser -u "$owner" -- env \
              HOME="$owner_home" \
              GIT_SSH_COMMAND="$git_ssh" \
              git -C "$flake" pull --ff-only; then
            log "pull failed; switching the checkout as it is"
          fi

          log "switch $attr"
          # Root opening a rebb-owned git checkout as git+file:// fails libgit2
          # "not owned by current user". path: uses the tree and skips that check.
          /run/current-system/sw/bin/nixos-rebuild switch --flake "path:$flake#$attr"
          log "gc (boot entries + store older than 30d)"
          ${denixGc}/bin/denix-gc
          log "done"
        '';
      };
    in
    {
      environment.systemPackages = [
        script
        denixGc
      ];
      systemd.services.denix-weekly-switch = {
        description = "Weekly Denix switch plus 30d GC for this host";
        serviceConfig = {
          Type = "oneshot";
          ExecStart = "${script}/bin/denix-weekly-switch";
        };
      };
      systemd.timers.denix-weekly-switch = {
        description = "Sunday 20:00 SAST Denix switch and 30d GC";
        wantedBy = [ "timers.target" ];
        timerConfig = {
          OnCalendar = "Sun 20:00:00";
          Persistent = true;
          Unit = "denix-weekly-switch.service";
        };
      };
    };
}
