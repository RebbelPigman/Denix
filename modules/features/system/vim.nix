{ self, inputs, ... }: {
  flake.nixosModules.vim = { pkgs, lib, ... }: {
    environment.systemPackages = with pkgs; [
      (vim-full.customize {
        name = "vim";
        vimrcConfig.customRC = ''
          set termguicolors
          set background=dark
          colorscheme catppuccin_mocha
        '';
        vimrcConfig.packages.catp = {
          start = [ vimPlugins.catppuccin-vim ];
        };
      })
    ];

    xdg.mime.defaultApplications = {
      "text/plain" = "vim.desktop";
      "text/*" = "vim.desktop";
      "application/json" = "vim.desktop";
      "application/x-shellscript" = "vim.desktop";
      "application/xml" = "vim.desktop";
      "application/yaml" = "vim.desktop";
      "application/toml" = "vim.desktop";
    };

    environment.sessionVariables = {
      EDITOR = "vim";
      VISUAL = "vim";
    };
  };
}
