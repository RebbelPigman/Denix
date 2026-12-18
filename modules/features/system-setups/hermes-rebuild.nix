{ ... }: {
  # Passwordless rebuild for the Hermes agent (no TTY / askpass).
  # Import from a host that already runs homeModules.agentgarden:
  #   self.nixosModules.hermesRebuild
  #
  # Never pass --sudo. That wraps activation as `sudo env -i … systemd-run …`,
  # which does not match any NOPASSWD rule.
  # Outer sudo on nixos-rebuild is already root, so test/boot/switch work on
  # every running generation that includes this module (nixos-rebuild is
  # always at /run/current-system/sw/bin). denix-rebuild is the same actions
  # with the flake evaluated as rebb, once that generation is current.
  # nix-collect-garbage only deletes profile links + unreferenced store paths.
  # Boot menu files on the ESP stay until switch-to-configuration boot.
  # denix-gc lives in denixWeeklySwitch (core); its sudo rule lives in lanSsh. It does not nix-env --set a new generation.
  flake.nixosModules.hermesRebuild =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      user = config.denix.user;
      flake = config.denix.flakePath;
      denixRebuild = pkgs.writeShellApplication {
        name = "denix-rebuild";
        runtimeInputs = [
          pkgs.coreutils
          pkgs.nix
          pkgs.nixos-rebuild
          pkgs.systemd
          pkgs.util-linux
        ];
        text = ''
          if [ "$#" -ne 1 ]; then
            echo "usage: denix-rebuild {test|boot|switch}" >&2
            exit 1
          fi

          action=$1
          case "$action" in
            test|boot|switch) ;;
            *)
              echo "usage: denix-rebuild {test|boot|switch}" >&2
              exit 1
              ;;
          esac

          if [ "$(id -u)" -ne 0 ]; then
            echo "denix-rebuild must run as root: sudo /run/current-system/sw/bin/denix-rebuild $action" >&2
            exit 1
          fi

          if [ "''${SUDO_USER:-}" != ${lib.escapeShellArg user} ]; then
            echo "denix-rebuild is only for ${user} via sudo" >&2
            exit 1
          fi

          host=$(tr -d '[:space:]' </etc/hostname)
          case "$host" in
            "")
              echo "denix-rebuild: empty /etc/hostname" >&2
              exit 1
              ;;
            default) attr=Default ;;
            *) attr=$host ;;
          esac

          flake=${lib.escapeShellArg flake}
          if [ ! -d "$flake" ]; then
            echo "denix-rebuild: missing flake $flake" >&2
            exit 1
          fi

          workdir=$(mktemp -d /tmp/denix-rebuild.XXXXXX)
          trap 'rm -rf "$workdir"' EXIT
          chown "''${SUDO_UID}:''${SUDO_GID}" "$workdir"

          (
            cd "$workdir"
            runuser -u ${lib.escapeShellArg user} -- env HOME=${lib.escapeShellArg "/home/${user}"} USER=${lib.escapeShellArg user} LOGNAME=${lib.escapeShellArg user} PATH="$PATH" \
              nixos-rebuild build --flake "$flake#$attr" \
              --override-input hermes-agent github:NousResearch/hermes-agent
          )

          result=$(readlink -f "$workdir/result")
          if [ ! -x "$result/bin/switch-to-configuration" ]; then
            echo "denix-rebuild: no switch-to-configuration in $result" >&2
            exit 1
          fi

          if [ "$action" = boot ] || [ "$action" = switch ]; then
            nix-env -p /nix/var/nix/profiles/system --set "$result"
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
            --unit="denix-rebuild-$action-$$" \
            "$result/bin/switch-to-configuration" "$action"
        '';
      };
    in
    {
      environment.systemPackages = [ denixRebuild ];
      security.sudo.extraRules = [
        {
          users = [ user ];
          commands = [
            {
              command = "/run/current-system/sw/bin/nixos-rebuild";
              options = [ "NOPASSWD" ];
            }
            {
              command = "/run/current-system/sw/bin/denix-rebuild";
              options = [ "NOPASSWD" ];
            }
          ];
        }
      ];
    };
}
