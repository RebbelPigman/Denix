{ ... }: {
  # OpenSSH + mDNS for Unison <-> Aurelius <-> Acetus.
  # Private keys live in ~/.ssh/id_ed25519_lan on each host (not this repo).
  # Client Host blocks: homeModules.lanSshClient.
  # Import from those hosts:
  #   self.nixosModules.lanSsh
  flake.nixosModules.lanSsh =
    { config, ... }:
    let
      user = config.denix.user;
    in
    {
      services.openssh = {
        enable = true;
        settings = {
          PasswordAuthentication = false;
          KbdInteractiveAuthentication = false;
        };
      };

      # Login shell stays bash (users.defaultUserShell): console, scripts,
      # `ssh host cmd`, scp/rsync. An interactive SSH session hands off to
      # fish if it is on PATH, else stays in bash. Kitty runs fish itself
      # (catfish), so it never goes through this. A `bash` typed inside
      # fish has fish as parent and is left alone.
      programs.fish.enable = true;
      programs.bash.interactiveShellInit = ''
        if [[ -n $SSH_TTY && -z $BASH_EXECUTION_STRING ]] &&
          [[ $(ps -o comm= -p $PPID) != fish ]] &&
          command -v fish >/dev/null; then
          shopt -q login_shell && exec fish --login || exec fish
        fi
      '';

      # Tailnet names for Unison and Aurelius, pinned because Tailscale runs with
      # --accept-dns=false (MagicDNS does not resolve locally). Acetus is not on
      # the tailnet yet.
      networking.extraHosts = ''
        100.108.173.102 unison.sokoke-saurolophus.ts.net
        100.124.8.69 aurelius.sokoke-saurolophus.ts.net
      '';

      services.avahi = {
        enable = true;
        nssmdns4 = true;
        settings.publish = {
          disable-publishing = false;
          publish-addresses = true;
          publish-workstation = true;
        };
      };

      # Unison key (rebb@lan) + Aurelius key (rebb@lan-aurelius). Private halves stay off-repo.
      users.users.${user}.openssh.authorizedKeys.keys = [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGvCM2N/+T32dZhEn3A2NeoO7JiAnIU2QwB5vOsDFMvu rebb@lan"
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIORpmSuKJvVLFaPteIgr3tNc8fDKaUPE7v261dP/Zms8 rebb@lan-aurelius"
      ];

      # Unattended remote rebuild/GC over SSH. denix-gc comes from denixWeeklySwitch (core).
      security.sudo.extraRules = [
        {
          users = [ user ];
          commands = [
            {
              command = "/run/current-system/sw/bin/nixos-rebuild";
              options = [ "NOPASSWD" ];
            }
            {
              command = "/run/current-system/sw/bin/denix-gc";
              options = [ "NOPASSWD" ];
            }
            {
              command = "/run/current-system/sw/bin/nix-collect-garbage --delete-older-than 30d";
              options = [ "NOPASSWD" ];
            }
            {
              command = "/run/current-system/sw/bin/nix-collect-garbage --delete-older-than 7d";
              options = [ "NOPASSWD" ];
            }
          ];
        }
      ];
    };
}
