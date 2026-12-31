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
          pkgs.curl
          pkgs.git
          pkgs.openssh
          pkgs.util-linux
        ];
        text = ''
          set -euo pipefail
          export PATH="/run/wrappers/bin:/run/current-system/sw/bin:$PATH"
          flake=${lib.escapeShellArg flake}
          statusfile=/var/lib/denix-weekly-switch/status
          nix=/run/current-system/sw/bin/nix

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

          pull=skipped
          pin=skipped
          push=skipped
          switch=skipped
          gc=skipped
          result=fail

          mkdir -p /var/lib/denix-weekly-switch
          chmod 0755 /var/lib/denix-weekly-switch
          tmp_status=$(mktemp /var/lib/denix-weekly-switch/status.XXXXXX)
          finish() {
            {
              echo "date=$(date -Iseconds)"
              echo "host=$host"
              echo "pull=$pull"
              echo "pin=$pin"
              echo "push=$push"
              echo "switch=$switch"
              echo "gc=$gc"
              echo "result=$result"
            } >"$tmp_status" || true
            mv -f "$tmp_status" "$statusfile" || true
            chmod 0644 "$statusfile" || true
          }
          trap finish EXIT

          # Unison owns the checkout: pull, re-pin, commit and push to GitHub.
          # Every other host builds Sunday's GitHub main (and its lock) itself.
          if [ "$host" = "Unison" ]; then
            if [ ! -d "$flake/.git" ]; then
              log "skip: no Denix checkout at $flake"
              pull=missing-checkout
              result=skip
              exit 0
            fi

            # Pull and pin as the checkout owner. System ssh_config Includes a
            # nix-store file owned by nobody; OpenSSH rejects it. -F skips that include.
            owner=$(stat -c %U "$flake")
            owner_home=$(getent passwd "$owner" | cut -d: -f6)
            git_ssh="ssh -F $owner_home/.ssh/config -o BatchMode=yes -o IdentitiesOnly=yes"
            as_owner() {
              runuser -u "$owner" -- env HOME="$owner_home" GIT_SSH_COMMAND="$git_ssh" "$@"
            }

            log "git pull --ff-only as $owner"
            if as_owner git -C "$flake" pull --ff-only; then
              pull=ok
            else
              pull=failed
              log "pull failed; switching the checkout as it is"
            fi

            # nixpkgs follows the nixos-unstable channel-tested rev only: branch
            # head runs ahead of Hydra, so its outputs have no binary cache.
            rev=$(curl -fsSL --max-time 60 https://channels.nixos.org/nixos-unstable/git-revision 2>/dev/null | tr -d '[:space:]' || true)
            case "$rev" in
              "" | *[!0-9a-f]*) rev="" ;;
            esac
            if [ -n "$rev" ] && [ "$(printf '%s' "$rev" | wc -c)" -ne 40 ]; then
              rev=""
            fi
            if [ -z "$rev" ]; then
              pin=unchanged
              log "nixos-unstable channel rev unavailable; keeping the lock as it is"
            else
              log "nix flake update with nixpkgs at nixos-unstable channel $rev as $owner"
              if as_owner "$nix" flake update --flake "$flake" --override-input nixpkgs "github:NixOS/nixpkgs/$rev"; then
                as_owner git -C "$flake" add flake.lock
                if as_owner git -C "$flake" diff --cached --quiet; then
                  pin="unchanged $(as_owner git -C "$flake" rev-parse --short HEAD)"
                elif as_owner git -C "$flake" commit -q -m "flake.lock: Sunday weekly pin"; then
                  pin="updated $(as_owner git -C "$flake" rev-parse --short HEAD)"
                else
                  pin=uncommitted
                  log "flake.lock updated but not committed"
                fi
              else
                pin=failed
                log "flake update failed; switching with the lock as it is"
              fi
            fi

            log "git push origin main as $owner"
            if as_owner git -C "$flake" push origin HEAD:main; then
              push=ok
            else
              push=failed
              result=fail
              log "push failed; other hosts build the previous GitHub main"
            fi
          else
            pin=github
          fi

          do_switch() {
            if [ "$host" = "Unison" ]; then
              # Root opening a rebb-owned git checkout as git+file:// fails
              # libgit2 "not owned by current user". path: uses the tree.
              /run/current-system/sw/bin/nixos-rebuild switch --flake "path:$flake#$attr"
            else
              /run/current-system/sw/bin/nixos-rebuild switch --refresh --flake "github:RebbelPigman/Denix#$attr"
            fi
          }

          log "switch $attr host=$host"
          out=$(mktemp)
          if do_switch >"$out" 2>&1; then
            tail -n 5 "$out"
            toplevel=$(grep -E '^/nix/store/' "$out" | tail -n 1 | tr -d '[:space:]' || true)
            live=$(readlink -f /run/current-system)
            version=$(cat "$live/nixos-version" 2>/dev/null || true)
            if [ -n "$toplevel" ] && [ "$toplevel" = "$live" ]; then
              switch="ok $version $live"
              log "verified live system $live"
            else
              switch="unverified live=$live printed=$toplevel"
              result=fail
              log "switch exited 0 but the live system does not match the new toplevel"
            fi
          else
            tail -n 30 "$out"
            switch=failed
            rm -f "$out"
            log "switch failed"
            exit 1
          fi
          rm -f "$out"

          log "gc (boot entries + store older than 30d)"
          if ${denixGc}/bin/denix-gc; then
            gen_count=$(find /nix/var/nix/profiles -maxdepth 1 -name 'system-*-link' | wc -l || true)
            gc="ok gens=$gen_count"
          else
            gc=failed
            result=fail
            log "gc failed"
            exit 1
          fi

          if [ "$result" != "fail" ]; then
            result=ok
          fi
          log "done result=$result"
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
