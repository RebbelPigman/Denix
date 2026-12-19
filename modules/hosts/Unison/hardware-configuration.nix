{ self, inputs, ... }: {

  flake.nixosModules.unisonHardware =
    {
      config,
      lib,
      pkgs,
      modulesPath,
      ...
    }:
    {
      imports = [
        (modulesPath + "/installer/scan/not-detected.nix")
      ];

      boot.initrd.availableKernelModules = [
        "xhci_pci"
        "ahci"
        "nvme"
        "usb_storage"
        "sd_mod"
        "sdhci_pci"
      ];
      boot.initrd.kernelModules = [ ];
      boot.kernelModules = [ "kvm-intel" ];
      boot.extraModulePackages = [ ];

      fileSystems."/" = {
        device = "/dev/disk/by-uuid/afd56eec-e9b9-491a-b056-1d414256f783";
        fsType = "ext4";
      };

      fileSystems."/boot" = {
        device = "/dev/disk/by-uuid/FBEC-3645";
        fsType = "vfat";
        options = [
          "fmask=0077"
          "dmask=0077"
        ];
      };

      fileSystems."/mnt/hdd" = {
        device = "/dev/disk/by-uuid/29479846-b470-4b3b-acbd-90d665e6f973";
        fsType = "ext4";
        options = [
          "defaults"
          "noatime"
        ];
      };

      # Bind-mount ~/Dropbox onto the ext4 HDD so Dropbox stays off the 256 GB
      # NVMe while preserving all ~/Dropbox paths. No `nofail`: never let
      # Dropbox start against an empty unmounted directory.
      fileSystems."/home/rebb/Dropbox" = {
        device = "/mnt/hdd/Dropbox";
        fsType = "none";
        options = [
          "bind"
          "x-systemd.requires-mounts-for=/mnt/hdd"
        ];
      };

      swapDevices = [ ];

      nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
      hardware.cpu.intel.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;

      # Intel CometLake-H UHD (00:02.0, i915) + NVIDIA TU117M GTX 1650 Mobile/Max-Q
      # (01:00.0, nouveau at install). PRIME offload keeps the iGPU as the
      # driving display; the dGPU wakes only via `nvidia-offload <cmd>`.
      services.xserver.videoDrivers = [ "nvidia" ];
      hardware.graphics.enable = true;
      hardware.nvidia = {
        modesetting.enable = true;
        open = false; # GTX 1650 (Turing TU117, non-RTX) has no open-kernel-module support
        package = config.boot.kernelPackages.nvidiaPackages.stable;
        powerManagement.enable = true;
        prime = {
          offload.enable = true;
          offload.enableOffloadCmd = true;
          intelBusId = "PCI:0@0:2:0";
          nvidiaBusId = "PCI:1@0:0:0";
        };
      };
    };

}
