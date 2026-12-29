{
  pkgs,
  pkgs-unstable,
  pkgs-master,
  hostClass,
  inputs,
  ...
}:
let
  zen-browser = inputs.zen-browser.packages.${pkgs.stdenv.hostPlatform.system}.default;
  helium-browser = inputs.helium.packages.x86_64-linux.default;
  darkline = inputs.darkline.packages.${pkgs.system}.default;
  deadlock-mod-manager = inputs.deadlock-mod-manager.packages.${pkgs.system}.nightly;
in
{
  home.packages =
    let
      common-unstable = with pkgs-unstable; [
        brave
      ];

      common = with pkgs; [
        python313

        hyprsunset
        hyprpicker
        grim
        slurp

        nixfmt
        nix-tree
        fastfetch
        ripgrep
        fd
        unzip
        zip
        wget
        tldr
        mtr
        wl-clipboard
        trashy
        nethogs
        puppeteer-cli
        playerctl
        micro-with-wl-clipboard

        pwvucontrol
        qdirstat
        cine
        gthumb
        pkgs-unstable.oculante
        alacritty
        teams-for-linux
        filen-cli
        filen-desktop
        remmina

        libreoffice
        hunspell
        hunspellDicts.pl_PL
        hunspellDicts.en_US
      ];

      hostSpecific = {
        desktop = with pkgs; [
          obs-studio
          krita
          poppler-utils
          wayvnc
          helium-browser
          devenv
          darkline
          deadlock-mod-manager
          # toybox
          # megacmd
          # zen-browser
        ];
        laptop = with pkgs; [
          bluetuith
          brightnessctl
          wtype
          gcc
          gnumake
        ];
      };
    in
    common ++ common-unstable ++ (hostSpecific.${hostClass} or [ ]);

  xdg.desktopEntries =
    let
      commonDesktopEntries = {
        nemo = {
          name = "Nemo (Files)";
          exec = "nemo %U";
          icon = "folder";
          comment = "Access and organize files";
          terminal = false;
          type = "Application";
          categories = [
            "GNOME"
            "GTK"
            "Utility"
            "Core"
          ];
          mimeType = [
            "inode/directory"
            "application/x-gnome-saved-search"
          ];
          startupNotify = false;
        };
      };
      hostEntries = {
        laptop = {
          #   code = {
          #     name = "Visual Studio Code (Wayland)";
          #     exec = "env ELECTRON_ENABLE_WAYLAND=1 GDK_BACKEND=wayland code --ozone-platform=wayland --new-window";
          #     categories = [
          #       "Utility"
          #       "TextEditor"
          #       "Development"
          #       "IDE"
          #     ];
          #     comment = "Code Editing. Redefined.";
          #     genericName = "Text Editor";
          #     icon = "vscode";
          #     type = "Application";
          #     startupNotify = true;
          #   };
        };
        desktop = {
        };
      };
    in
    commonDesktopEntries // (hostEntries.${hostClass} or { });
}
