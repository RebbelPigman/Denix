{ ... }:
{
  # llama.cpp local LLM runner, CUDA build for the Unison GTX 1650 (Turing, sm_75, 4 GB).
  # Import only on Unison:
  #   self.nixosModules.llamaCpp
  #
  # CUDA is built for sm_75 only. The nixpkgs default compiles every capability
  # and takes hours. Last -D wins in CMake, so the appended flag overrides the default.
  # No CUDA binary cache is configured; nixos-rebuild compiles this locally (~20-40 min).
  #
  # Qwen4 GGUFs declare general.architecture = qwen4exp (HF model_type qwen4_moe).
  # nixpkgs llama-cpp 1.1.0 has it, plus --ple for the per-layer n-gram table.
  #
  # Models live on the NVMe root, never ~/Dropbox: /home/rebb/Models/llama/.
  # CUDA does not need nvidia-offload; that wrapper is only for PRIME rendering.
  flake.nixosModules.llamaCpp =
    { pkgs, lib, ... }:
    let
      llama = (pkgs.llama-cpp.override { cudaSupport = true; }).overrideAttrs (old: {
        cmakeFlags = (old.cmakeFlags or [ ]) ++ [
          (lib.cmakeFeature "CMAKE_CUDA_ARCHITECTURES" "75")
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
