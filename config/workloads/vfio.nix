{ lib, config, pkgs, ... }:

{
  options.modules.vfio.enable = lib.mkEnableOption "libvirt/KVM virtualization (virt-manager + VirtIO-GPU 3D)";

  config = lib.mkIf config.modules.vfio.enable {
    boot.kernelModules = [ "kvm-amd" ];

    virtualisation.libvirtd = {
      enable = true;
      qemu = {
        package = pkgs.qemu_kvm;
        runAsRoot = true;
        swtpm.enable = true; # TPM 2.0 support if ever needed
      };
    };

    # Allow libvirt's NAT bridge (DHCP, DNS, etc.) through the NixOS nftables firewall.
    networking.firewall.trustedInterfaces = [ "virbr0" ];

    virtualisation.spiceUSBRedirection.enable = true;
    programs.virt-manager.enable = true;

    users.users."kaushik".extraGroups = [ "libvirtd" "kvm" ];
  };
}
