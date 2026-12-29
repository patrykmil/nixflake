{ inputs, pkgs, ... }:
{
  xdg.portal = {
    enable = true;

    extraPortals = [
      inputs.luciole.packages.${pkgs.stdenv.hostPlatform.system}.default
    ];

    # The gtk backend comes from programs.hyprland / programs.umbriel
    # (wayland-session.nix), which add it to extraPortals.

    # xdg-desktop-portal reads <desktop>-portals.conf first, then portals.conf.
    # Keep umbriel first in the fallback so the running compositor's backend
    # wins when XDG_CURRENT_DESKTOP is not published by the session.
    config = {
      common = {
        default = [ "umbriel" "gtk" ];
        "org.freedesktop.impl.portal.FileChooser" = [ "luciole" "gtk" ];
      };
      hyprland = {
        default = [ "hyprland" "gtk" ];
        "org.freedesktop.impl.portal.FileChooser" = [ "luciole" "gtk" ];
      };
      umbriel = {
        default = [ "umbriel" "gtk" ];
        "org.freedesktop.impl.portal.FileChooser" = [ "luciole" "gtk" ];
      };
    };
  };
}
