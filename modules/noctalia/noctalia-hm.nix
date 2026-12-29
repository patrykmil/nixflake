{ pkgs, config, inputs, ... }:
let
  flakeDir = "${config.home.homeDirectory}/flakes";
in
{

  xdg.configFile."noctalia/config.toml".source =
    config.lib.file.mkOutOfStoreSymlink "${flakeDir}/modules/noctalia/noctalia.toml";

  xdg.dataFile."noctalia/plugins/monitors".source = inputs.monitors-plugin;

  xdg.dataFile."noctalia/plugins/groups".source = inputs.groups-plugin;

}
