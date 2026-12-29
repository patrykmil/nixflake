{ config, ... }:
let
  flakeDir = "${config.home.homeDirectory}/flakes";
in
{
  programs.wezterm.enable = true;

  xdg.configFile."wezterm/wezterm.lua".source =
    config.lib.file.mkOutOfStoreSymlink "${flakeDir}/modules/wezterm/wezterm.lua";
}
