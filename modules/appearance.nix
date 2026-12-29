{
  pkgs,
  hostClass,
  ...
}:
{
  gtk = {
    enable = true;
    colorScheme = "dark";
    iconTheme = {
      name = "Papirus-Dark";
      package = pkgs.papirus-nord.override {
        accent = "snowstorm1";
      };
    };
  };

  home.pointerCursor = {
    name =
      if hostClass == "desktop" then "Bibata-Modern-Amber" else "Bibata-Modern-Classic";
    package = pkgs.bibata-cursors;
    size = 24;
    gtk.enable = true;
    x11.enable = true;
  };

  fonts.fontconfig = {
    enable = true;
    defaultFonts = {
      monospace = [ "CaskaydiaMono Nerd Font Mono" ];
      serif = [ "CaskaydiaMono Nerd Font Propo" ];
      sansSerif = [ "CaskaydiaMono Nerd Font Propo" ];
    };
  };
}
