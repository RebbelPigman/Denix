{ self, inputs, ... }:
{
  flake.nixosModules.fastfetch =
    { pkgs, lib, ... }:
    let
      c = self.lib.theme.colors;
    in
    {
      environment.systemPackages = with pkgs; [
        fastfetch
      ];

      # Modules key is the whole output. A colors-only file prints the logo and no text.
      environment.etc."fastfetch/config.jsonc".text = ''
        // Catppuccin Mocha. Mauve keys, blue title and logo.
        {
          "$schema": "https://github.com/fastfetch-cli/fastfetch/raw/dev/doc/json_schema.json",
          "logo": {
            "padding": { "right": 3 },
            "color": { "1": "${c.blue}", "2": "${c.mauve}" }
          },
          "display": {
            "separator": " › ",
            "color": {
              "keys": "${c.mauve}",
              "title": "${c.blue}",
              "output": "${c.text}",
              "separator": "${c.overlay0}"
            },
            "key": { "width": 16, "type": "both-1" },
            "brightColor": false,
            "size": { "ndigits": 1 },
            "temp": {
              "color": { "green": "${c.green}", "yellow": "${c.yellow}", "red": "${c.red}" }
            },
            "bar": {
              "char": { "elapsed": "━", "total": "─" },
              "border": { "left": "", "right": "" },
              "color": { "total": "${c.surface1}" },
              "width": 10
            },
            "percent": {
              "type": ["num", "bar", "num-color", "bar-monochrome"],
              "color": { "green": "${c.green}", "yellow": "${c.yellow}", "red": "${c.red}" }
            }
          },
          "modules": [
            "title",
            "separator",
            "os",
            "host",
            { "type": "kernel", "format": "{sysname} {release}" },
            "uptime",
            { "type": "packages", "format": "{nix-system} system · {nix-user} user" },
            "shell",
            { "type": "display", "key": "Display", "format": "{width}x{height} · {refresh-rate} Hz · {inch}\"" },
            { "type": "de", "key": "DE" },
            { "type": "wm", "key": "WM" },
            { "type": "theme", "format": "{theme1}" },
            { "type": "icons", "format": "{icons1}" },
            { "type": "terminal", "key": "Term" },
            { "type": "cpu", "temp": true },
            { "type": "gpu", "format": "{name}{?temperature} · {temperature}{?}" },
            "memory",
            { "type": "disk", "folders": "/", "key": "Disk" },
            { "type": "localip", "key": "IP", "format": "{ipv4} ({ifname})" },
            { "type": "battery", "key": "Battery" },
            "break",
            { "type": "colors", "symbol": "circle" }
          ]
        }
      '';
    };
}
