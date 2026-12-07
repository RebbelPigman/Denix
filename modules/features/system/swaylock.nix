{ self, inputs, ... }: {
  flake.nixosModules.swaylock = { pkgs, lib, ... }:
  let
    swaylockConf = pkgs.writeText "swaylock.config" ''
      ignore-empty-password
      color=1e1e2e
      inside-color=1e1e2e
      inside-clear-color=1e1e2e
      inside-caps-lock-color=1e1e2e
      inside-ver-color=1e1e2e
      inside-wrong-color=1e1e2e
      key-hl-color=a6e3a1
      bs-hl-color=f38ba8
      caps-lock-key-hl-color=fab387
      caps-lock-bs-hl-color=f38ba8
      layout-bg-color=1e1e2e
      layout-border-color=1e1e2e
      layout-text-color=cdd6f4
      line-color=1e1e2e
      line-clear-color=1e1e2e
      line-caps-lock-color=1e1e2e
      line-ver-color=1e1e2e
      line-wrong-color=1e1e2e
      ring-color=cba6f7
      ring-clear-color=f9e2af
      ring-caps-lock-color=fab387
      ring-ver-color=89b4fa
      ring-wrong-color=f38ba8
      separator-color=1e1e2e
      text-color=cdd6f4
      text-clear-color=cdd6f4
      text-caps-lock-color=cdd6f4
      text-ver-color=cdd6f4
      text-wrong-color=cdd6f4
    '';
  in {
    environment.systemPackages = with pkgs; [
      (lib.hiPrio (writeShellScriptBin "swaylock" ''
        exec ${lib.getExe swaylock} --config ${swaylockConf} "$@"
      ''))
    ];
  };
}
