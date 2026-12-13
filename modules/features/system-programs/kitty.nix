{ self, inputs, ... }:
{
  perSystem =
    { pkgs, ... }:
    let
      f = self.lib.theme.fonts;
    in
    {
      packages.myKittyConfig = pkgs.writeText "kitty.conf" ''
        font_family ${f.mono}
        bold_font auto
        italic_font auto
        clear_all_shortcuts yes
        confirm_os_window_close 0
        shell_integration enabled
        enabled_layouts tall
        include ${pkgs.kitty-themes}/share/kitty-themes/themes/Catppuccin-Mocha.conf
        tab_bar_background none
        map control+shift+v paste_from_clipboard
        map control+shift+c copy_to_clipboard
        map alt+j next_window
        map alt+k previous_window
        map alt+h previous_tab
        map alt+l next_tab
        map alt+control+h move_tab_backward
        map alt+control+l move_tab_forward
        map alt+control+j move_window_forward
        map alt+control+k move_window_backward
        map control+shift+t set_tab_title
        map alt+t new_tab
        map alt+q close_tab
        map alt+v launch --location=split
        map alt+y launch yazi
        map alt+b launch lynx
        map alt+return launch nvim
      '';
    };

  flake.nixosModules.kitty =
    { pkgs, lib, ... }:
    {
      environment.systemPackages = with pkgs; [
        kitty
      ];

      environment.etc."xdg/kitty/kitty.conf".source =
        lib.mkDefault
          self.packages.${pkgs.stdenv.hostPlatform.system}.myKittyConfig;

      environment.sessionVariables.TERMINAL = "kitty";
    };
}
