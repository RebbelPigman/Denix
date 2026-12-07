{ ... }: {
  # Cursor IDE. pkgs.code-cursor. Main program is cursor.
  # homeModules.agents imports this. Do not also import it from a host
  # that already imports agents or hermes.
  flake.homeModules.cursor = { pkgs, ... }: {
    home.packages = [
      pkgs.code-cursor
    ];
  };
}
