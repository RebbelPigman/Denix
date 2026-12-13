{ self, inputs, ... }:
{
  flake.nixosModules.fzf =
    { pkgs, lib, ... }:
    let
      c = self.lib.theme.colors;
    in
    {
      environment.systemPackages = with pkgs; [
        fzf
      ];

      environment.sessionVariables.FZF_DEFAULT_OPTS = "--color=bg+:${c.surface0},bg:${c.base},spinner:${c.rosewater},hl:${c.red} --color=fg:${c.text},header:${c.red},info:${c.mauve},pointer:${c.rosewater} --color=marker:${c.lavender},fg+:${c.text},prompt:${c.mauve},hl+:${c.red} --color=selected-bg:${c.surface1} --color=border:${c.surface0},label:${c.text}";
    };
}
