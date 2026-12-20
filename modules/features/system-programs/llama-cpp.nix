{ ... }:
{
  # llama.cpp local LLM runner, CUDA build for the Unison GTX 1650 (Turing, sm_75, 4 GB).
  # Import only on Unison:
  #   self.nixosModules.llamaCpp
  #
  # Pinned to an upstream release tag, not nixpkgs 1.1.0 (build 12774). 1.1.0 has the
  # qwen4exp arch but not the "qwen4" pre-tokenizer, so Qwen4 GGUFs fail with
  # "unknown pre-tokenizer type: 'qwen4'". Upstream added it in #33626 (2026-12-03).
  # To bump: set tag/rev, set src hash from
  #   nix flake prefetch --json github:ggml-org/llama.cpp/<rev>
  # then build once with npmDepsHash = lib.fakeHash and copy the "got:" hash.
  # Drop this override when nixpkgs llama-cpp passes the tag.
  #
  # CUDA is built for sm_75 only. The nixpkgs default compiles every capability
  # and takes hours. Last -D wins in CMake, so appended flags override the defaults.
  # No CUDA binary cache is configured; nixos-rebuild compiles this locally (~2 h).
  #
  # Qwen4 GGUFs: keep the n-gram table (per_layer_token_embd, the -00002 shard or
  # --ple file) on CPU with -ot per_layer_token_embd=CPU; mmap reads it on demand.
  # Models live on the NVMe root, never ~/Dropbox: /home/rebb/Models/llama/.
  # CUDA does not need nvidia-offload; that wrapper is only for PRIME rendering.
  flake.nixosModules.llamaCpp =
    { pkgs, lib, ... }:
    let
      tag = "b13527";
      rev = "055a5ff6dc75d2d1bd8b98ea808ee3dac367a904";
      llama = (pkgs.llama-cpp.override { cudaSupport = true; }).overrideAttrs (old: {
        version = "0-${tag}";
        src = pkgs.fetchFromGitHub {
          owner = "ggml-org";
          repo = "llama.cpp";
          inherit rev;
          hash = "sha256-E6AWRqoRZi2mauo9GoGHNq9xJ2bvSvDzKJvKb8SzzBY=";
        };
        npmDepsHash = "sha256-DTRhawes52okfj8z8F5fhrU7KeAOUoxyAcb1xaaRyiw=";
        cmakeFlags = (old.cmakeFlags or [ ]) ++ [
          (lib.cmakeFeature "CMAKE_CUDA_ARCHITECTURES" "75")
          (lib.cmakeFeature "LLAMA_BUILD_NUMBER" (lib.removePrefix "b" tag))
          (lib.cmakeFeature "LLAMA_BUILD_COMMIT" (builtins.substring 0 7 rev))
        ];
      });
    in
    {
      environment.systemPackages = [ llama ];
      systemd.tmpfiles.rules = [
        "d /home/rebb/Models 0755 rebb users -"
        "d /home/rebb/Models/llama 0755 rebb users -"
      ];
    };
}
