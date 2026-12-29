{
  config,
  pkgs,
  hostName,
  ...
}:

let
  flakeDir = "${config.home.homeDirectory}/flakes";
in
{
  xdg.configFile."mimeapps.list".source =
    config.lib.file.mkOutOfStoreSymlink "${flakeDir}/modules/mimeapps.list";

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
