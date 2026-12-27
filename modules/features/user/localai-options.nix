{ ... }:
{
  # Shared options and shell snippets for the local-AI modules (llamaCpp, comfyui,
  # training). Each of them imports localAiOptions, deduplicated via `key`, so any
  # one can be used alone. No enable flags: importing a module turns it on.

  # Bash fragments for writeShellApplication scripts. Callers need coreutils
  # (all three) in runtimeInputs.
  flake.lib.localAiShell =
    {
      pkgs,
      lib,
      config,
    }:
    let
      cfg = config.denix.localai;
    in
    {
      # Take the shared GPU lock on fd 9, or exit 75. The fd survives `exec`, so
      # the final program holds the lock itself and frees it when it dies. This
      # is not `flock <file> <cmd>`: that leaves no room for a message after
      # exec, and its forked parent dies on Ctrl-C while llama-cli keeps running.
      gpuLock = name: ''
        gpu_lock=${lib.escapeShellArg cfg.gpuLockFile}
        mkdir -p "$(dirname "$gpu_lock")"
        exec 9>"$gpu_lock"
        if ! ${pkgs.util-linux}/bin/flock -n -E 75 9; then
          echo "${name}: GPU busy, another local-AI job holds $gpu_lock." >&2
          echo "${name}: quit the running chat or training job, or run comfyui-stop, then retry." >&2
          exit 75
        fi
      '';

      # Environment for PyPI wheels (torch and friends) in uv venvs. Libraries come
      # from the store, so no .gcroots directory is needed for them.
      wheelEnv = ''
        export LD_LIBRARY_PATH=${
          lib.escapeShellArg (
            lib.makeLibraryPath [
              pkgs.stdenv.cc.cc.lib
              pkgs.zlib
              pkgs.zstd
              pkgs.libGL
              pkgs.glib
            ]
            + ":/run/opengl-driver/lib"
          )
        }
        ${lib.optionalString (
          cfg.cudaArch != null
        ) "export TORCH_CUDA_ARCH_LIST=${lib.escapeShellArg cfg.cudaArch}"}
        export UV_PYTHON_DOWNLOADS=never
        if [ ! -d "''${TMPDIR:-}" ] || [ ! -w "''${TMPDIR:-}" ]; then
          export TMPDIR=/tmp
        fi
      '';

      # Strip --anytime from the arguments. Without it, refuse to continue outside
      # 00:00-05:59 SAST (Unison's metered window). TZDIR is pinned because glibc
      # silently falls back to UTC when it cannot find the zone.
      meteredWindow = name: ''
        anytime=0
        args=()
        for arg in "$@"; do
          if [ "$arg" = "--anytime" ]; then
            anytime=1
          else
            args+=("$arg")
          fi
        done
        set -- "''${args[@]}"
        if [ "$anytime" -eq 0 ]; then
          hour=$(TZDIR=${pkgs.tzdata}/share/zoneinfo TZ=Africa/Johannesburg date +%H)
          case "$hour" in
            00 | 01 | 02 | 03 | 04 | 05) ;;
            *)
              echo "${name}: metered connection, downloads run only 00:00-05:59 SAST (hour is now $hour)." >&2
              echo "${name}: pass --anytime to override." >&2
              exit 1
              ;;
          esac
        fi
      '';
    };

  flake.homeModules.localAiOptions = {
    key = "denix-localai-options";
    imports = [
      (
        { config, lib, ... }:
        {
          options.denix.localai = {
            cudaArch = lib.mkOption {
              type = lib.types.nullOr lib.types.str;
              default = null;
              example = "8.6";
              description = ''
                CUDA compute capability in dotted TORCH_CUDA_ARCH_LIST form.
                llama.cpp gets the CMake form without the dot ("86"). null leaves
                TORCH_CUDA_ARCH_LIST unset and is only valid without a CUDA
                llama.cpp build.
              '';
            };
            usePrimeOffload = lib.mkOption {
              type = lib.types.bool;
              default = false;
              description = ''
                Start ComfyUI through /run/current-system/sw/bin/nvidia-offload
                (hardware.nvidia.prime.offload.enableOffloadCmd).
              '';
            };
            gpuLockFile = lib.mkOption {
              type = lib.types.str;
              default = "${config.home.homeDirectory}/.cache/localai-gpu.lock";
              defaultText = lib.literalExpression ''"''${config.home.homeDirectory}/.cache/localai-gpu.lock"'';
              description = "flock file shared by every local-AI wrapper: one GPU job at a time.";
            };
          };
        }
      )
    ];
  };
}
