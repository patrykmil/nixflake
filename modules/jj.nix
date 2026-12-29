{ config, ... }:
{
  programs.jujutsu = {
    enable = true;
    settings = {
      user = {
        name = "patrykmil";
      };
    };
  };

  xdg.configFile."jj/conf.d/private.toml".source =
    config.lib.file.mkOutOfStoreSymlink config.age.secrets.jjconfig.path;
}
