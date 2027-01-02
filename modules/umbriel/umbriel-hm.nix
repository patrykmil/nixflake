{
  config,
  pkgs,
  pkgs-unstable,
  hostClass,
  ...
}:
let
  flakeDir = "${config.home.homeDirectory}/flakes";
in
{
  home.packages = with pkgs-unstable; [
    wl-gammarelay-rs
    (pkgs.writeShellScriptBin "noctalia-umbriel" ''
      export NOCTALIA_CONFIG_HOME="$HOME/.config/noctalia-umbriel"
      export NOCTALIA_STATE_HOME="$HOME/.local/state/noctalia-umbriel"
      exec noctalia "$@"
    '')
    (pkgs.writeShellScriptBin "umbriel-dock-sync" ''
      # Keep the dock always visible and space-reserving in stacking, matching
      # modules/hyprland/modules/floating.lua's floating workspace mode.
      until noctalia-umbriel msg config-get dock.auto_hide >/dev/null 2>&1; do
        sleep 0.2
      done

      umbriel subscribe workspaces | ${pkgs.jq}/bin/jq --unbuffered --raw-output '
        [.data[] | select(.focused)][0].layout // ""
      ' | while IFS= read -r layout; do
        if [ "$layout" = "stacking" ]; then
          auto_hide=false
          reserve_space=true
        else
          auto_hide=true
          reserve_space=false
        fi
        key="$auto_hide:$reserve_space"
        if [ "$key" != "$last" ]; then
          last="$key"
          noctalia-umbriel msg config-set dock.smart_auto_hide false >/dev/null
          noctalia-umbriel msg config-set dock.auto_hide "$auto_hide" >/dev/null
          noctalia-umbriel msg config-set dock.reserve_space "$reserve_space" >/dev/null
        fi
      done
    '')
    (pkgs.writeScriptBin "umbriel-float-place" ''
      export UMBRIEL_SOCKET="$XDG_RUNTIME_DIR/umbriel-$WAYLAND_DISPLAY.sock"
      exec ${pkgs.python3}/bin/python3 "${flakeDir}/modules/umbriel/umbriel-float-place.py" "$@"
    '')
  ];

  # Tiny generated entrypoint; real config stays symlinked so Umbriel
  # live-reloads on save. noctalia.toml is pre-declared here because this
  # file is read-only in the store — Noctalia can't add the include itself,
  # it only writes noctalia.toml (enable the Umbriel template in Settings).
  xdg.configFile."umbriel/config.toml".text = ''
    [include]
    files = ["umbriel-common.toml", "umbriel-${hostClass}.toml"]

    [include.optional]
    files = ["~/.config/umbriel/noctalia.toml"]
  '';

  xdg.configFile."umbriel/umbriel-common.toml".source =
    config.lib.file.mkOutOfStoreSymlink "${flakeDir}/modules/umbriel/umbriel-common.toml";

  xdg.configFile."umbriel/umbriel-${hostClass}.toml".source =
    config.lib.file.mkOutOfStoreSymlink "${flakeDir}/modules/umbriel/umbriel-${hostClass}.toml";

  xdg.configFile."noctalia-umbriel/noctalia/config.toml".source =
    config.lib.file.mkOutOfStoreSymlink "${flakeDir}/modules/noctalia/noctalia-umbriel.toml";
}
