{ ... }:
{
  # GardenDecider v1 local scorer (Model A) for the Hermes decider-routing plugin.
  # Imported by homeModules.agentgarden. Do not import it separately.
  # Code, model and thresholds live in ~/Dropbox/AgentGarden/Projects/GardenDecider (not this repo):
  #   serve/gardendecider_server.py, models/v1/model_a_clean.joblib, serve/config.json.
  # Binds 127.0.0.1:18421. CPU only, never imports torch. The plugin fails open to
  # each girl's mid tier when this unit is down, so Hermes never waits on it.
  # The model was pickled with scikit-learn 1.10.0. nixpkgs 1.9.1 loads it with an
  # InconsistentVersionWarning at start and gives identical probabilities (checked
  # 2026-12-20). Re-check if nixpkgs scikit-learn changes major/minor again.
  flake.homeModules.gardendecider =
    { pkgs, config, ... }:
    let
      root = "${config.home.homeDirectory}/Dropbox/AgentGarden/Projects/GardenDecider";
      python = pkgs.python3.withPackages (p: [
        p.numpy
        p.scipy
        p.scikit-learn
        p.joblib
      ]);
    in
    {
      systemd.user.services.gardendecider = {
        Unit = {
          Description = "GardenDecider v1 local scorer (Model A, 127.0.0.1:18421) for Hermes decider-routing";
          # Before only. After=default.target plus WantedBy=default.target made an
          # ordering cycle that systemd broke by dropping jobs.
          Before = [ "hermes-agent.service" ];
          ConditionPathExists = "${root}/serve/gardendecider_server.py";
        };
        Service = {
          Type = "simple";
          ExecStart = "${python}/bin/python ${root}/serve/gardendecider_server.py";
          WorkingDirectory = "${root}/serve";
          Environment = [
            "OMP_NUM_THREADS=1"
            "OPENBLAS_NUM_THREADS=1"
            "MKL_NUM_THREADS=1"
            "CUDA_VISIBLE_DEVICES="
            "PYTHONDONTWRITEBYTECODE=1"
          ];
          Restart = "always";
          RestartSec = 3;
          NoNewPrivileges = true;
          MemoryMax = "600M";
        };
        Install.WantedBy = [ "default.target" ];
      };
    };
}
