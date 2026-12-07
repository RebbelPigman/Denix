{ self, inputs, ... }: {
  flake.nixosModules.mpv = { pkgs, lib, ... }: {
    environment.systemPackages = with pkgs; [
      mpv
    ];

    environment.etc."mpv/mpv.conf".text = ''
      background-color='#1e1e2e'
      osd-color='#cdd6f4'
      osd-border-color='#1e1e2e'
      osd-shadow-color='#181825'
    '';

    xdg.mime.defaultApplications = {
      "audio/mpeg" = "mpv.desktop";
      "audio/ogg" = "mpv.desktop";
      "audio/wav" = "mpv.desktop";
      "audio/aac" = "mpv.desktop";
      "audio/flac" = "mpv.desktop";
      "audio/mp4" = "mpv.desktop";
      "audio/webm" = "mpv.desktop";
      "audio/*" = "mpv.desktop";

      "video/mp4" = "mpv.desktop";
      "video/webm" = "mpv.desktop";
      "video/ogg" = "mpv.desktop";
      "video/x-matroska" = "mpv.desktop";   # .mkv
      "video/quicktime" = "mpv.desktop";   # .mov
      "video/x-msvideo" = "mpv.desktop";   # .avi
      "video/mp2t" = "mpv.desktop";        # .ts
      "video/*" = "mpv.desktop";
    };
  };
}
