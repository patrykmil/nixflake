{ inputs, pkgs-unstable, ... }:
{
  disabledModules = [ "virtualisation/virtualbox-host.nix" ];
  imports = [ "${inputs.nixpkgs-unstable}/nixos/modules/virtualisation/virtualbox-host.nix" ];

  virtualisation.virtualbox.host = {
    enable = true;
    package = pkgs-unstable.virtualbox;
    enableExtensionPack = true;
  };
}
