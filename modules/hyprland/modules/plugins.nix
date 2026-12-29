{
  inputs,
  pkgs,
  pkgs-unstable,
  config,
  ...
}:
let
  flakeDir = "${config.home.homeDirectory}/flakes";

  gloview = pkgs-unstable.hyprlandPlugins.mkHyprlandPlugin {
    pluginName = "gloview";
    version = "0.3.0";
    src = inputs.gloview;

    nativeBuildInputs = [
      pkgs.cmake
      pkgs.pkg-config
    ];
    buildInputs = [ pkgs.luajit ];

    postInstall = ''
      ln -sf gloview.so "$out/lib/libgloview.so"
    '';

    meta.homepage = "https://github.com/fedsfarm/gloview";
  };

  scrolloverview = pkgs-unstable.hyprlandPlugins.mkHyprlandPlugin {
    hyprland = pkgs-unstable.hyprland;
    pluginName = "scrolloverview";
    version = inputs.hyprland-scroll-overview.shortRev or "unknown";
    src = inputs.hyprland-scroll-overview;

    nativeBuildInputs = [ pkgs.pkg-config ];
    buildInputs = [ pkgs-unstable.lua5_4 ];

    dontUseCmakeConfigure = true;
    # Hyprland's hook trampoline doesn't relocate the early `je` in renderRect;
    # a null damage pointer takes that branch and jumps into the next trampoline slot.
    postPatch = ''
      substituteInPlace Window.cpp --replace-fail \
        "reinterpret_cast<RectFn>(rectHook->m_original)" \
        "if (!adjusted.damage) adjusted.damage = &ctx.m_data.damage; reinterpret_cast<RectFn>(rectHook->m_original)"
    '';
    buildPhase = ''
      runHook preBuild
      export SCROLLOVERVIEW_BUILD_VERSION="${inputs.hyprland-scroll-overview.shortRev or "unknown"}"
      make all
      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      mkdir -p "$out/lib"
      mv scrolloverview.so "$out/lib/libscrolloverview.so"
      runHook postInstall
    '';

    meta.homepage = "https://github.com/yayuuu/hyprland-scroll-overview";
  };

  titlebars = pkgs-unstable.hyprlandPlugins.mkHyprlandPlugin {
    pluginName = "hyprbars";
    version = "0.1.0";
    src = inputs.omarchy-titlebars;

    nativeBuildInputs = [
      pkgs.cmake
      pkgs.pkg-config
    ];
    buildInputs = [ pkgs-unstable.hyprland ];
    postInstall = ''
      ln -sf "$out/lib/omarchy-hyprland-titlebars/titlebars.so" "$out/lib/libhyprbars.so"
    '';

    meta.homepage = "https://github.com/omacom/omarchy-hyprland-titlebars";
  };
in
{
  wayland.windowManager.hyprland = {
    plugins = [
      # gloview
      scrolloverview
      titlebars
    ];
  };

  # The out-of-store Lua entrypoint cannot interpolate plugin store paths.
  # This generated file bridges that gap.
  xdg.configFile."hypr/nix-plugins.lua".text = ''
    hl.plugin.load("${titlebars}/lib/libhyprbars.so")
    hl.plugin.load("${scrolloverview}/lib/libscrolloverview.so")
    hl.on("hyprland.start", function()
      hl.exec_cmd("${pkgs.dbus}/bin/dbus-update-activation-environment --systemd DISPLAY HYPRLAND_INSTANCE_SIGNATURE WAYLAND_DISPLAY XDG_CURRENT_DESKTOP XDG_SESSION_TYPE && systemctl --user stop hyprland-session.target && systemctl --user start hyprland-session.target")
    end)
  '';
}