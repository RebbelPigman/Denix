{ self, inputs, ... }: {
  flake.nixosModules.yazi = { pkgs, lib, ... }:
  let
    system = pkgs.stdenv.hostPlatform.system;
    myQutebrowser = self.packages.${system}.myQutebrowser;
    yaziFlavors = pkgs.fetchFromGitHub {
      owner = "yazi-rs";
      repo = "flavors";
      rev = "38c08d8eb9ea0d28c8c911a249a08f27ba2151ac";
      hash = "sha256-lITDt1QvL54u6gbJiGixPyP6lk72f3rkiNPDrUg6G8I=";
    };
  in {
    environment.systemPackages = with pkgs; [
      yazi
    ];

    # Setting up yazi to open things propperly

    programs.yazi = {
      enable = true;
      flavors.catppuccin-mocha = "${yaziFlavors}/catppuccin-mocha.yazi";
      settings = {
        theme.flavor.dark = "catppuccin-mocha";
        yazi = {
        # === Text ===
					opener = {
            edit = [{
			      run = ''${pkgs.vim}/bin/vim "$@"'';
				  desc = "Edit with Vim";
				  block = true; }
            ];

			  # === Media ===
            open = [{
			      run = ''${myQutebrowser}/bin/qutebrowser --target window "$@"'';
				  desc = "Open in qutebrowser";
				  orphan = true;
				}];
            play = [{
			      run = ''${pkgs.mpv}/bin/mpv "$@"'';
				  desc = "Play in mpv";
				  orphan = true; }
            ];
          };
        };
      };
    };
  };
}
