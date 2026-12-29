{ config, inputs, pkgs, ... }:
let
  flakeDir = "${config.home.homeDirectory}/flakes";
  luciole = inputs.luciole.packages.${pkgs.stdenv.hostPlatform.system}.default;
in
{

  home.packages = [
    luciole
  ];

  xdg.configFile."luciole/config.toml".source =
    config.lib.file.mkOutOfStoreSymlink "${flakeDir}/modules/luciole/luciole.toml";
}
