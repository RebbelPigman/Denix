{ ... }: {
  # programs.nix-ld: lets foreign dynamically-linked Linux binaries that
  # tools download at runtime (VS Code/Cursor extension backends, rust-analyzer
  # prebuilts, etc.) find a dynamic linker and common libs on NixOS, which has
  # no /lib64/ld-linux-x86-64.so.2 or FHS paths of its own. Needed on Aurelius
  # for the Google.google-antigravity Cursor extension's downloaded backend.
  flake.nixosModules.nixLd = { ... }: {
    programs.nix-ld.enable = true;
  };
}
