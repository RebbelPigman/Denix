{ ... }:
{
  # llama.cpp local LLM runner, CUDA build for the Unison GTX 1650 (Turing, sm_75, 4 GB),
  # plus the local chat launchers. Home Manager module, imported by
  # homeModules.agentgarden (Unison). Do not import it separately.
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
  # Models live on the NVMe root, never ~/Dropbox: ~/Models/llama/.
  # CUDA does not need nvidia-offload; that wrapper is only for PRIME rendering.
  #
  # Launchers: `qwen-2b`, `qwen-new`, `qwen-4b`, `qwen-unc`, `gemma4-e4b`,
  # each `<name> [girl] [llama-cli args]`.
  # Old names `qwen3.5`, `qwen4`, `qwen3.5-4b`, `qwen3.5-35b` remain as temporary bridges.
  # girl = any ~/Dropbox/AgentGarden/Library/QAC/PersonaVault/<girl>.md (case-insensitive;
  # README, _TEMPLATE, index skipped), loaded with -sysf; none = plain chat.
  # Fish completes vault basenames (also skips EXAMPLE-mira-bell).
  # Settings tested on the GTX 1650 (one model on the GPU at a time):
  # qwen3.5 64k f16 KV ~2.6 GB VRAM; qwen4 32k q8_0 KV ~3.67 GB of 3.73.
  # qwen3.5-4b (Qwen3.5-4B Uncensored Aggressive) 16k q8_0 KV ~38 t/s, ~3.5 GB free;
  # gemma4-e4b (Gemma-4-E4B Heretic) 8k f16 KV ~33 t/s, its PLE table stays on CPU.
  # qwen3.5-35b (Qwen3.5-35B-A3B Uncensored Aggressive IQ4_XS) --n-cpu-moe 40, 8k q8_0 KV,
  # ~23.5 t/s warm; cold start pages 18.6 GB in from NVMe (~5.9 t/s). No n-gram table,
  # so no -ot per_layer_token_embd.
  flake.homeModules.llamaCpp =
    {
      pkgs,
      lib,
      config,
      ...
    }:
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
      gardenDir = "${config.home.homeDirectory}/Dropbox/AgentGarden";
      personaVault = "${gardenDir}/Library/QAC/PersonaVault";
      modelDir = "${config.home.homeDirectory}/Models/llama";
      mkLocalChat =
        name: modelArgs:
        pkgs.writeShellApplication {
          inherit name;
          runtimeInputs = [ pkgs.coreutils ];
          text = ''
            shopt -s nullglob
            persona=()
            if [ $# -gt 0 ] && [ "''${1#-}" = "$1" ]; then
              want=''${1,,}
              for f in ${lib.escapeShellArg personaVault}/*.md; do
                girl=$(basename "$f" .md)
                case "$girl" in
                  README | _TEMPLATE | index) continue ;;
                esac
                if [ "$girl" = "$want" ]; then
                  persona=(-sysf "$f")
                  break
                fi
              done
              if [ ''${#persona[@]} -eq 0 ]; then
                echo "${name}: no Garden persona '$1' in PersonaVault" >&2
                exit 1
              fi
              shift
            fi
            exec ${llama}/bin/llama-cli ${modelArgs} -fa on -rea off --temp 0.7 "''${persona[@]}" "$@"
          '';
        };
      chats = {
        "qwen-2b" = "-m ${modelDir}/Qwen3.5-2B/Qwen3.5-2B-Q4_K_M.gguf -ngl 99 -c 65536";
        "qwen-new" =
          "-m ${modelDir}/Qwen4-35B-A3B/UD-Q4_K_M/Qwen4-35B-A3B-UD-Q4_K_M-00001-of-00002.gguf -ngl 99 --n-cpu-moe 40 -ot per_layer_token_embd=CPU -c 32768 -ctk q8_0 -ctv q8_0";
        "qwen-4b" =
          "-m ${modelDir}/Qwen3.5-4B-Uncensored-Aggressive/Qwen3.5-4B-Uncensored-Aggressive-Q4_K_M.gguf -ngl 99 -c 16384 -ctk q8_0 -ctv q8_0";
        "qwen-unc" =
          "-m ${modelDir}/Qwen3.5-35B-A3B-Uncensored-Aggressive/IQ4_XS.gguf -ngl 99 --n-cpu-moe 40 -c 8192 -ctk q8_0 -ctv q8_0";
        "gemma4-e4b" =
          "-m ${modelDir}/Gemma-4-E4B-Heretic/gemma-4-E4B-it-ultra-uncensored-heretic-Q4_K_M.gguf -ngl 99 -c 8192";
        # Temporary bridges for the old names; remove ~2027-01-08.
        "qwen3.5" = "-m ${modelDir}/Qwen3.5-2B/Qwen3.5-2B-Q4_K_M.gguf -ngl 99 -c 65536";
        qwen4 = "-m ${modelDir}/Qwen4-35B-A3B/UD-Q4_K_M/Qwen4-35B-A3B-UD-Q4_K_M-00001-of-00002.gguf -ngl 99 --n-cpu-moe 40 -ot per_layer_token_embd=CPU -c 32768 -ctk q8_0 -ctv q8_0";
        "qwen3.5-4b" =
          "-m ${modelDir}/Qwen3.5-4B-Uncensored-Aggressive/Qwen3.5-4B-Uncensored-Aggressive-Q4_K_M.gguf -ngl 99 -c 16384 -ctk q8_0 -ctv q8_0";
        "qwen3.5-35b" =
          "-m ${modelDir}/Qwen3.5-35B-A3B-Uncensored-Aggressive/IQ4_XS.gguf -ngl 99 --n-cpu-moe 40 -c 8192 -ctk q8_0 -ctv q8_0";
      };
    in
    {
      home.packages = [ llama ] ++ lib.mapAttrsToList mkLocalChat chats;
      xdg.configFile = lib.mapAttrs' (
        name: _:
        lib.nameValuePair "fish/completions/${name}.fish" {
          text = ''
            complete -c ${name} -f -n __fish_is_first_arg -a "(path basename -E ${personaVault}/*.md | string match -v -r '^(README|_TEMPLATE|index|EXAMPLE-mira-bell)\$')" -d "Garden persona"
          '';
        }
      ) chats;
      systemd.user.tmpfiles.rules = [ "d ${modelDir} 0755 - - -" ];
    };
}
