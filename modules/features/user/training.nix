{ self, ... }:
{
  # Manual LoRA training venvs, one per tool. Imported by homeModules.localAi, or alone.
  # No services, no autostart, no downloads during activation.
  #
  #   localai-train-setup <llm|lora> [--anytime]   create or re-point the venv, install the tool
  #   localai-train <llm|lora> <command...>        run a command (or script.py) in it
  #   localai-train-pip <llm|lora> <args...>       uv pip in it
  # The tool name comes first. setup and pip run only 00:00-05:59 SAST unless given
  # --anytime anywhere after it. torch and torchvision install from wheels only.
  #
  # llm  = unsloth / peft / trl, from localai-requirements-llm.txt
  # lora = kohya-ss/sd-scripts, from localai-requirements-lora.txt + its own requirements
  # Both lists are baked into the store: rebuild after editing them.
  #
  # 4 GB of VRAM covers small QLoRA runs (about 1-3B models, short sequences, batch 1)
  # and SD 1.5 LoRA at 512px with gradient checkpointing. SDXL and Flux do not fit.
  flake.homeModules.training = {
    key = "denix-training";
    imports = [
      self.homeModules.localAiOptions
      (
        {
          pkgs,
          lib,
          config,
          ...
        }:
        let
          home = config.home.homeDirectory;
          cfg = config.denix.localai.training;
          shell = self.lib.localAiShell { inherit pkgs lib config; };
          toolList = lib.concatStringsSep "|" cfg.tools;

          # Never compile torch from an sdist: fail when no wheel matches. `uv pip`
          # spells this --only-binary; --no-build-package is for uv sync/run/add.
          torchWheelsOnly = "--only-binary torch --only-binary torchvision";

          # Reads the tool from $1, shifts it off, and sets $tool and $venv.
          selectTool = name: usage: ''
            tool=''${1:-}
            case "$tool" in
              ${lib.concatMapStringsSep " | " lib.escapeShellArg cfg.tools}) shift ;;
              *)
                echo "usage: ${name} <${toolList}> ${usage}" >&2
                exit 2
                ;;
            esac
            venv=${lib.escapeShellArg cfg.dir}/venv-"$tool"
          '';
          needVenv = name: ''
            if [ ! -x "$venv/bin/python" ]; then
              echo "${name}: no working venv at $venv, run localai-train-setup $tool first." >&2
              exit 1
            fi
          '';

          train = pkgs.writeShellApplication {
            name = "localai-train";
            runtimeInputs = [ pkgs.coreutils ];
            text = ''
              ${selectTool "localai-train" "<command...>"}
              if [ $# -eq 0 ]; then
                echo "localai-train: no command given." >&2
                exit 2
              fi
              ${needVenv "localai-train"}
              ${shell.gpuLock "localai-train"}
              ${shell.wheelEnv}
              export VIRTUAL_ENV="$venv"
              export PATH="$venv/bin:$PATH"
              export HF_HOME=${lib.escapeShellArg cfg.hfCache}
              export HF_HUB_CACHE=${lib.escapeShellArg "${cfg.hfCache}/hub"}
              case "$1" in
                *.py) exec python "$@" ;;
                *) exec "$@" ;;
              esac
            '';
          };

          trainPip = pkgs.writeShellApplication {
            name = "localai-train-pip";
            runtimeInputs = [
              pkgs.coreutils
              pkgs.git
              pkgs.uv
            ];
            text = ''
              ${selectTool "localai-train-pip" "<uv pip args...> [--anytime]"}
              ${shell.meteredWindow "localai-train-pip"}
              ${needVenv "localai-train-pip"}
              ${shell.wheelEnv}
              export VIRTUAL_ENV="$venv"
              # Only these subcommands build packages; list, show, ... reject the flags.
              case "''${1:-}" in
                install | sync)
                  subcommand=$1
                  shift
                  exec uv pip "$subcommand" ${torchWheelsOnly} "$@"
                  ;;
                *) exec uv pip "$@" ;;
              esac
            '';
          };

          trainSetup = pkgs.writeShellApplication {
            name = "localai-train-setup";
            runtimeInputs = [
              pkgs.coreutils
              pkgs.git
              pkgs.uv
            ];
            text = ''
              ${selectTool "localai-train-setup" "[--anytime]"}
              ${shell.meteredWindow "localai-train-setup"}
              ${shell.wheelEnv}
              if [ -d "$venv/lib" ] && [ ! -d "$venv/lib/python${cfg.python.pythonVersion}" ]; then
                echo "localai-train-setup: $venv is not a Python ${cfg.python.pythonVersion} venv. Move it aside and run this again." >&2
                exit 1
              fi
              # Always run: --allow-existing re-points bin/python, including one that
              # still works but targets an old store path, and keeps installed packages.
              uv venv --allow-existing --python ${cfg.python.interpreter} "$venv"
              export VIRTUAL_ENV="$venv"
              case "$tool" in
                llm)
                  uv pip install ${torchWheelsOnly} -r ${./localai-requirements-llm.txt}
                  ;;
                lora)
                  sd_scripts=${lib.escapeShellArg "${cfg.dir}/sd-scripts"}
                  if [ ! -d "$sd_scripts" ]; then
                    git clone https://github.com/kohya-ss/sd-scripts "$sd_scripts"
                  fi
                  # One resolve over both lists. sd-scripts' requirements end with
                  # `-e .`, which needs the checkout as cwd.
                  cd "$sd_scripts" && uv pip install ${torchWheelsOnly} \
                    -r ${./localai-requirements-lora.txt} -r requirements.txt
                  ;;
                *)
                  echo "localai-train-setup: no install recipe for $tool. The empty venv is at $venv, fill it with localai-train-pip." >&2
                  ;;
              esac
            '';
          };
        in
        {
          options.denix.localai.training = {
            dir = lib.mkOption {
              type = lib.types.str;
              default = "${home}/AI/train";
              defaultText = lib.literalExpression ''"''${config.home.homeDirectory}/AI/train"'';
              description = "Holds venv-<tool>/ and sd-scripts/. Keep it on the NVMe.";
            };
            dataDir = lib.mkOption {
              type = lib.types.str;
              default = "${home}/AI/train/data";
              defaultText = lib.literalExpression ''"''${config.home.homeDirectory}/AI/train/data"'';
              description = "Datasets and training outputs. Created only; pass paths to the trainer yourself.";
            };
            hfCache = lib.mkOption {
              type = lib.types.str;
              default = "${home}/AI/train/hf";
              defaultText = lib.literalExpression ''"''${config.home.homeDirectory}/AI/train/hf"'';
              description = "HF_HOME for localai-train. HF_HUB_CACHE is its hub/ subdirectory.";
            };
            python = lib.mkOption {
              type = lib.types.package;
              default = pkgs.python312;
              defaultText = lib.literalExpression "pkgs.python312";
              description = "Interpreter localai-train-setup builds the venvs from.";
            };
            tools = lib.mkOption {
              type = lib.types.nonEmptyListOf lib.types.str;
              default = [
                "llm"
                "lora"
              ];
              description = ''
                Tool names the wrappers accept. Only llm and lora have an install
                recipe; any other name gets an empty venv.
              '';
            };
          };

          config = {
            home.packages = [
              train
              trainPip
              trainSetup
            ];

            # `d-` for the same reason as in comfyui.nix.
            systemd.user.tmpfiles.rules = [
              "d ${cfg.dir} - - - -"
              "d- ${cfg.dataDir} - - - -"
              "d- ${cfg.hfCache} - - - -"
            ];
          };
        }
      )
    ];
  };
}
