{ self, inputs, ... }: {

  flake.nixosModules.acetusHardware =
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
        "ehci_pci"
        "ahci"
        "xhci_pci"
        "usb_storage"
        "sd_mod"
        "sr_mod"
        "sdhci_pci"
      ];
      boot.initrd.kernelModules = [ ];
      boot.kernelModules = [ "kvm-intel" ];
      boot.extraModulePackages = [ ];

      # Intel CPU is already implied by kvm-intel / updateMicrocode; i915/modesetting
      # stays; the dGPU drivers stay unloaded. If the only GPU were NVIDIA, sway would
      # have no device — Rebb ordered the deactivate anyway.
      boot.blacklistedKernelModules = [
        "nouveau"
        "nvidia"
        "nvidia_drm"
        "nvidia_modeset"
        "nvidia_uvm"
      ];
      boot.extraModprobeConfig = ''
        blacklist nouveau
        blacklist nvidia
        blacklist nvidia_drm
        blacklist nvidia_modeset
        blacklist nvidia_uvm
        install nouveau /bin/false
        install nvidia /bin/false
        install nvidia_drm /bin/false
        install nvidia_modeset /bin/false
        install nvidia_uvm /bin/false
      '';

      fileSystems."/" = {
        device = "/dev/disk/by-uuid/4e99c4ef-b315-489f-a8bf-fed314e04c19";
        fsType = "ext4";
      };

      swapDevices = [ ];

      nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
      hardware.cpu.intel.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
    };
}
