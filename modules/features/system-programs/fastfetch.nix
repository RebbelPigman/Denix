{ self, inputs, ... }: {
  flake.nixosModules.fastfetch = { pkgs, lib, ... }: {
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
          "color": { "1": "#89b4fa", "2": "#cba6f7" }
        },
        "display": {
          "separator": " › ",
          "color": {
            "keys": "#cba6f7",
            "title": "#89b4fa",
            "output": "#cdd6f4",
            "separator": "#6c7086"
          },
          "key": { "width": 16, "type": "both-1" },
          "brightColor": false,
          "size": { "ndigits": 1 },
          "temp": {
            "color": { "green": "#a6e3a1", "yellow": "#f9e2af", "red": "#f38ba8" }
          },
          "bar": {
            "char": { "elapsed": "━", "total": "─" },
            "border": { "left": "", "right": "" },
            "color": { "total": "#45475a" },
            "width": 10
          },
          "percent": {
            "type": ["num", "bar", "num-color", "bar-monochrome"],
            "color": { "green": "#a6e3a1", "yellow": "#f9e2af", "red": "#f38ba8" }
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
