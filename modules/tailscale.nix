{ lib, pkgs, hostClass, ... }:
let
  # libvirt only accepts RELATED,ESTABLISHED into its NAT network, so new
  # connections from the tailnet are rejected by LIBVIRT_FWI. The chain is
  # rebuilt whenever the network starts, so (re)add the rule from a hook.
  libvirtForwardHook = pkgs.writeShellScript "tailscale-libvirt-forward" ''
    [ "$1" = "default" ] && [ "$2" = "started" ] || exit 0
    ${pkgs.iptables}/bin/iptables -C LIBVIRT_FWI -i tailscale0 -o virbr0 -d 192.168.122.0/24 -j ACCEPT 2>/dev/null ||
      ${pkgs.iptables}/bin/iptables -I LIBVIRT_FWI 1 -i tailscale0 -o virbr0 -d 192.168.122.0/24 -j ACCEPT
  '';
in
{
  services.tailscale = {
    enable = true;
    useRoutingFeatures = lib.mkIf (hostClass == "desktop") "server";
  };

  networking.firewall = lib.mkIf (hostClass == "desktop") {
    trustedInterfaces = [ "tailscale0" ];
  };

  virtualisation.libvirtd.hooks.network = lib.mkIf (hostClass == "desktop") {
    tailscale-forward = libvirtForwardHook;
  };
}
