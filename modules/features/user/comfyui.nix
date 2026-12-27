{ self, ... }:
{
  # ComfyUI in a uv venv, run on demand. Imported by homeModules.localAi, or alone.
  # Nix owns the wrappers, environment, and unit. The app checkout (<dir>/app), the
  # venv (<dir>/venv), and models stay mutable and are never fetched by activation.
  #
  #   comfyui-start / comfyui-stop   user service, never started automatically
  #   comfyui-run [args]             foreground; what the service executes
  #   comfyui-setup                  create or re-point the venv, install requirements
  #   comfyui-update                 git pull + requirements
  #   comfyui-pip <args>             uv pip inside the venv
  # setup, update, and pip run only 00:00-05:59 SAST unless given --anytime.
  #
  # The venv's bin/python is a symlink into the store. The wrappers keep the current
  # cfg.python alive, but after a nixpkgs python bump the old target is eventually
  # garbage collected. comfyui-setup re-points it in place.
  #
  # An older hand-made <dir>/start.sh and <dir>/.gcroots are not used or touched.
  # Keep .gcroots until comfyui-setup has run once: it may be the only GC root of
  # the interpreter that venv was created with.
  flake.homeModules.comfyui = {
    key = "denix-comfyui";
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
          localai = config.denix.localai;
          cfg = localai.comfyui;
          shell = self.lib.localAiShell { inherit pkgs lib config; };

          appDir = "${cfg.dir}/app";
          venvDir = "${cfg.dir}/venv";
          venvPython = "${venvDir}/bin/python";

          needVenv = name: ''
            if [ ! -x ${lib.escapeShellArg venvPython} ]; then
              echo "${name}: no working venv at ${venvDir}, run comfyui-setup first." >&2
              exit 1
            fi
          '';
          needApp = name: ''
            if [ ! -f ${lib.escapeShellArg "${appDir}/main.py"} ]; then
              echo "${name}: no ComfyUI checkout at ${appDir}. Clone it first:" >&2
              echo "  git clone https://github.com/comfyanonymous/ComfyUI ${appDir}" >&2
              exit 1
            fi
          '';

          comfyuiRun = pkgs.writeShellApplication {
            name = "comfyui-run";
            runtimeInputs = [ pkgs.coreutils ];
            text = ''
              ${needApp "comfyui-run"}
              ${needVenv "comfyui-run"}
              ${shell.gpuLock "comfyui-run"}
              ${shell.wheelEnv}
              cd ${lib.escapeShellArg appDir}
              exec ${lib.optionalString localai.usePrimeOffload "/run/current-system/sw/bin/nvidia-offload "}${
                lib.escapeShellArgs (
                  [
                    venvPython
                    "main.py"
                    "--listen"
                    cfg.host
                    "--port"
                    (toString cfg.port)
                    "--output-directory"
                    cfg.outputDir
                  ]
                  ++ cfg.extraArgs
                )
              } "$@"
            '';
          };

          comfyuiStart = pkgs.writeShellApplication {
            name = "comfyui-start";
            runtimeInputs = [
              pkgs.coreutils
              pkgs.systemd
            ];
            text = ''
              ${needApp "comfyui-start"}
              ${needVenv "comfyui-start"}
              systemctl --user start comfyui.service
              # A failed Condition or a busy GPU does not fail `systemctl start`.
              sleep 2
              if ! systemctl --user --quiet is-active comfyui.service; then
                echo "comfyui-start: comfyui.service is not running (GPU busy, or output disk not mounted?)." >&2
                echo "comfyui-start: see journalctl --user -u comfyui.service -n 30" >&2
                exit 1
              fi
              echo "ComfyUI starting on http://${cfg.host}:${toString cfg.port} (log: journalctl --user -fu comfyui.service)"
            '';
          };

          comfyuiStop = pkgs.writeShellApplication {
            name = "comfyui-stop";
            runtimeInputs = [ pkgs.systemd ];
            text = ''
              systemctl --user stop comfyui.service
            '';
          };

          comfyuiPip = pkgs.writeShellApplication {
            name = "comfyui-pip";
            runtimeInputs = [
              pkgs.coreutils
              pkgs.git
              pkgs.uv
            ];
            text = ''
              ${needVenv "comfyui-pip"}
              ${shell.meteredWindow "comfyui-pip"}
              ${shell.wheelEnv}
              export VIRTUAL_ENV=${lib.escapeShellArg venvDir}
              exec uv pip "$@"
            '';
          };

          # The window is checked once per command, so the nested comfyui-pip gets
          # --anytime and cannot stop halfway when the clock reaches 06:00.
          installRequirements = ''
            if [ -f ${lib.escapeShellArg "${appDir}/requirements.txt"} ]; then
              ${comfyuiPip}/bin/comfyui-pip --anytime install -r ${lib.escapeShellArg "${appDir}/requirements.txt"}
            fi
          '';

          comfyuiUpdate = pkgs.writeShellApplication {
            name = "comfyui-update";
            runtimeInputs = [
              pkgs.coreutils
              pkgs.git
            ];
            text = ''
              ${needApp "comfyui-update"}
              ${needVenv "comfyui-update"}
              ${shell.meteredWindow "comfyui-update"}
              git -C ${lib.escapeShellArg appDir} pull --ff-only
              ${installRequirements}
            '';
          };

          comfyuiSetup = pkgs.writeShellApplication {
            name = "comfyui-setup";
            runtimeInputs = [
              pkgs.coreutils
              pkgs.uv
            ];
            text = ''
              ${needApp "comfyui-setup"}
              ${shell.meteredWindow "comfyui-setup"}
              if [ -d ${lib.escapeShellArg "${venvDir}/lib"} ] \
                && [ ! -d ${lib.escapeShellArg "${venvDir}/lib/python${cfg.python.pythonVersion}"} ]; then
                echo "comfyui-setup: ${venvDir} is not a Python ${cfg.python.pythonVersion} venv. Move it aside and run this again." >&2
                exit 1
              fi
              # --allow-existing re-points bin/python and keeps installed packages.
              UV_PYTHON_DOWNLOADS=never uv venv --allow-existing \
                --python ${cfg.python.interpreter} ${lib.escapeShellArg venvDir}
              ${installRequirements}
            '';
          };
        in
        {
          options.denix.localai.comfyui = {
            dir = lib.mkOption {
              type = lib.types.str;
              default = "${home}/AI/ComfyUI";
              defaultText = lib.literalExpression ''"''${config.home.homeDirectory}/AI/ComfyUI"'';
              description = "ComfyUI root holding app/ (git checkout) and venv/. Keep it on the NVMe.";
            };
            outputDir = lib.mkOption {
              type = lib.types.str;
              default = "${cfg.dir}/output";
              defaultText = lib.literalExpression ''"''${config.denix.localai.comfyui.dir}/output"'';
              description = "Generated images (--output-directory).";
            };
            host = lib.mkOption {
              type = lib.types.str;
              default = "127.0.0.1";
              description = "Listen address. ComfyUI has no authentication, so keep it on loopback.";
            };
            port = lib.mkOption {
              type = lib.types.port;
              default = 8188;
              description = "Listen port.";
            };
            extraArgs = lib.mkOption {
              type = lib.types.listOf lib.types.str;
              default = [ ];
              example = [
                "--lowvram"
                "--fp32-vae"
              ];
              description = "Extra main.py arguments, for example low-VRAM flags for the host's GPU.";
            };
            python = lib.mkOption {
              type = lib.types.package;
              default = pkgs.python312;
              defaultText = lib.literalExpression "pkgs.python312";
              description = "Interpreter comfyui-setup builds the venv from.";
            };
          };

          config = {
            home.packages = [
              comfyuiRun
              comfyuiStart
              comfyuiStop
              comfyuiPip
              comfyuiUpdate
              comfyuiSetup
            ];

            # `d-`: a failure (HDD not mounted, /mnt/hdd not writable) must not fail
            # systemd-tmpfiles, which Home Manager runs during activation. Mode is
            # left as "-" so existing directories keep theirs.
            systemd.user.tmpfiles.rules = [
              "d ${cfg.dir} - - - -"
            ]
            # The default outputDir sits in cfg.dir, which already has its line.
            ++ lib.optional (dirOf cfg.outputDir != cfg.dir) "d- ${dirOf cfg.outputDir} - - - -"
            ++ [ "d- ${cfg.outputDir} - - - -" ];

            # On demand only: no Install section, so nothing ever pulls it in.
            systemd.user.services.comfyui = {
              Unit = {
                Description = "ComfyUI (${cfg.host}:${toString cfg.port}, on demand)";
              }
              // lib.optionalAttrs (lib.hasPrefix "/mnt/hdd/" cfg.outputDir) {
                ConditionPathIsMountPoint = "/mnt/hdd";
              };
              Service = {
                ExecStart = "${comfyuiRun}/bin/comfyui-run";
                WorkingDirectory = appDir;
                Restart = "no";
                # Custom nodes are arbitrary third-party code. "-" skips paths a
                # host does not have. ~/Dropbox is a bind mount of /mnt/hdd/Dropbox
                # on Unison, so both names have to be hidden.
                InaccessiblePaths = [
                  "-%h/Hermes"
                  "-%h/.ssh"
                  "-%h/Dropbox"
                  "-/mnt/hdd/Dropbox"
                  "-%h/.gemini"
                  "-%h/.claude"
                  "-%h/.config/rclone"
                  "-%h/.config/gh"
                  "-%h/.local/share/kwalletd"
                ];
              };
            };
          };
        }
      )
    ];
  };
}
