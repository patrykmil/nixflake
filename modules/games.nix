{ pkgs, user, ... }:
  let
  # Epic's bundled Proton loads GnuTLS at runtime for Windows HTTPS.
  epicAppimageRun = pkgs.appimage-run.override { extraPkgs = pkgs: [ pkgs.gnutls ]; };
in
{
  programs.steam.enable = true;
  environment.systemPackages = with pkgs; [
    heroic
    mangohud
    appimage-run
    (writeShellScriptBin "epic-games-launcher" ''
      # Epic's GE-Proton bundles libxkbcommon 0.9.2, which shadows the host copy SDL3 needs.
      ${pkgs.findutils}/bin/find "$HOME/.local/share/com.epicgames.eglv2/compat/runtime" \
        -path '*/files/lib/*-linux-gnu/libxkbcommon.so.0' -delete 2>/dev/null || true
      exec ${epicAppimageRun}/bin/appimage-run /home/${user}/Apps/EpicGamesLauncher-x86_64.AppImage "$@"
    '')
    (makeDesktopItem {
      name = "epic-games-launcher";
      desktopName = "Epic Games Launcher";
      exec = "epic-games-launcher %U";
      icon = "epic-games-launcher";
      type = "Application";
      categories = [ "Game" ];
    })
  ];

  environment.sessionVariables = {
    STEAM_EXTRA_COMPAT_TOOLS_PATHS = "\${HOME}/.config/heroic/tools/proton";
  };
}
