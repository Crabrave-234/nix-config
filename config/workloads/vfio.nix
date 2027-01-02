{ config, lib, pkgs, ... }:

let
  # AMD Radeon RX 5500M (Navi 14) — IOMMU groups 12 & 13 (cleanly isolated)
  dgpuPciAddr = "0000:03:00.0";
  dgpuIds = "1002:7340,1002:ab38"; # VGA/Display controller + HDMI Audio
  lookingGlassShm = "/dev/shm/looking-glass";
in
{
  options.modules.vfio.enable = lib.mkEnableOption "libvirt/KVM with static VFIO RX 5500M passthrough and Looking Glass";

  config = lib.mkIf config.modules.vfio.enable {
    boot.kernelParams = [
      "amd_iommu=on"
      "iommu=pt"
      "vfio-pci.ids=${dgpuIds}"
      "vfio-pci.disable_idle_d3=1"
    ];

    # Include VFIO modules in initrd; NixOS 26.11 uses systemd initrd, so
    # load order before amdgpu is enforced via softdep in extraModprobeConfig below.
    boot.initrd.kernelModules = [
      "vfio_pci"
      "vfio"
      "vfio_iommu_type1"
    ];

    boot.extraModulePackages = [
      config.boot.kernelPackages.vendor-reset
    ];

    boot.kernelModules = [
      "kvm-amd"
      "vhost_net" # kernel-space virtio network acceleration
      "vendor-reset"
    ];

    boot.extraModprobeConfig = ''
      softdep amdgpu pre: vfio-pci
      softdep snd_hda_intel pre: vfio-pci
      options vfio-pci ids=${dgpuIds} disable_idle_d3=1
    '';

    # Prevent TLP (configured in hardware.nix) from putting the VFIO-bound dGPU into D3hot/D3cold.
    services.tlp.settings.RUNTIME_PM_DRIVER_DENYLIST = lib.mkForce "xhci_hcd vfio-pci";

    # Keep RX 5500M out of D3cold and enable vendor-reset's device_specific reset method.
    systemd.services.vfio-vendor-reset = {
      description = "Configure RX 5500M power state and reset_method (vendor-reset)";
      after = [ "systemd-modules-load.service" ];
      wants = [ "systemd-modules-load.service" ];
      wantedBy = [ "multi-user.target" ];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        ExecStart = pkgs.writeShellScript "vfio-set-reset-method" ''
          set -euo pipefail
          for addr in 0000:03:00.0 0000:03:00.1; do
            base="/sys/bus/pci/devices/$addr"
            if [ -w "$base/d3cold_allowed" ]; then
              echo 0 > "$base/d3cold_allowed"
            fi
            if [ -w "$base/power/control" ]; then
              echo on > "$base/power/control"
            fi
          done
          dev="/sys/bus/pci/devices/${dgpuPciAddr}/reset_method"
          if [ ! -w "$dev" ]; then
            echo "WARNING: $dev not writable; vendor-reset not applied" >&2
            exit 0
          fi
          echo device_specific > "$dev"
          echo "Set $dev -> $(cat "$dev")"
        '';
      };
    };

    virtualisation.libvirtd = {
      enable = true;
      onBoot = "ignore";
      onShutdown = "shutdown"; # avoid dumping VM RAM to NVMe on host shutdown
      qemu = {
        package = pkgs.qemu_kvm;
        runAsRoot = true;
        swtpm.enable = true; # TPM 2.0 for Windows 11
        vhostUserPackages = [ pkgs.virtiofsd ]; # fast host <-> guest shared folders
      };
    };

    # Allow libvirt's NAT bridge (DHCP, DNS, etc.) through the NixOS nftables firewall.
    networking.firewall.trustedInterfaces = [ "virbr0" ];

    virtualisation.spiceUSBRedirection.enable = true;
    programs.virt-manager.enable = true;

    # Looking Glass B7 shared-memory file (64 MB is configured in the VM's ivshmem-plain XML).
    systemd.tmpfiles.rules = [
      "f ${lookingGlassShm} 0660 kaushik qemu-libvirtd -"
    ];

    environment.systemPackages = with pkgs; [
      looking-glass-client
      virt-viewer
      pciutils
    ];

    users.users."kaushik".extraGroups = [ "libvirtd" "kvm" ];
  };
}
