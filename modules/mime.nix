{
  config,
  pkgs,
  hostName,
  ...
}:

{
  xdg.mimeApps = {
    enable = true;
    defaultApplications = {
      "application/pdf" = [ "brave-browser.desktop" ];
      "text/" = [
        "code.desktop"
        "Helix.desktop"
      ];
      "image/" = [ "oculante.desktop" ];

      "inode/directory" = [ "dev.noctalia.luciole.desktop" ];
      "application/x-gnome-saved-search" = [ "dev.noctalia.luciole.desktop" ];

      "video/" = [ "io.github.diegopvlk.Cine.desktop" ];
      "audio/" = [ "io.github.diegopvlk.Cine.desktop" ];
    };
  };

  home.sessionVariables = {
    EDITOR = "code --wait";
    TERMINAL = "wezterm";
  };

  xdg.terminal-exec = {
    enable = true;
    settings = {
      default = [ "org.wezfurlong.wezterm.desktop" ];
    };
  };

  dconf = {
    settings = {
      "org/cinnamon/desktop/applications/terminal" = {
        exec = "wezterm start --cwd .";
      };
    };
  };
}
