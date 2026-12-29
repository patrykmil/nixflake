{ pkgs, config, inputs, ... }:
let
  wallpaperSchedule = pkgs.writeShellScriptBin "wallpaperSchedule" ''
    exec "${toString ./.}/wallpaper-schedule.py" "$@"
  '';
in
{
  imports = [
    ./screenshot.nix
    ./monitor-toggle.nix
    ./vnc.nix
    ./getenv.nix
    ./zipignore.nix
    ./unstore.nix
    ./onepage-pdf/onepage-pdf.nix
  ];

  home.packages = [
    (pkgs.writeScriptBin "bright" ''
      exec ${pkgs.lua}/bin/lua "${config.home.homeDirectory}/flakes/modules/scripts/brightness.lua" "$@"
    '')
    (pkgs.writeScriptBin "idleInhibitor" ''
      exec "${toString ./.}/idle-inhibitor.py" "$@"
    '')
    (pkgs.writeScriptBin "wallpaperFill" ''
      exec "${toString ./.}/fill-wallpapers.py" "$@"
    '')
    (pkgs.writeScriptBin "list-updates" ''
      exec "${toString ./.}/list-updates.py" "$@"
    '')
    (pkgs.writeScriptBin "workgroups" ''
      exec ${pkgs.python3}/bin/python3 "${inputs.groups-plugin}/cli/workgroups.py" "$@"
    '')
    wallpaperSchedule
  ];

  systemd.user.services.wallpaper-schedule = {
    Unit = {
      Description = "Set wallpaper based on current hour";
      After = [ "graphical-session.target" ];
      PartOf = [ "graphical-session.target" ];
    };
    Service = {
      Type = "oneshot";
      ExecStart = "${wallpaperSchedule}/bin/wallpaperSchedule";
    };
  };

  systemd.user.timers.wallpaper-schedule = {
    Unit = {
      Description = "Run wallpaper-schedule every hour";
    };
    Timer = {
      OnCalendar = "hourly";
      Persistent = true;
    };
    Install = {
      WantedBy = [ "timers.target" ];
    };
  };

  xdg.configFile."fish/completions/bright.fish".source = ./completions/bright.fish;
  xdg.configFile."fish/completions/idleInhibitor.fish".source = ./completions/idleInhibitor.fish;
  xdg.configFile."fish/completions/screencapture.fish".source = ./completions/screencapture.fish;
  xdg.configFile."fish/completions/monitorToggle.fish".source = ./completions/monitorToggle.fish;
  xdg.configFile."fish/completions/vnc.fish".source = ./completions/vnc.fish;
  xdg.configFile."fish/completions/list-updates.fish".source = ./completions/list-updates.fish;
  xdg.configFile."fish/completions/onepage-pdf.fish".source = ./completions/onepage-pdf.fish;
}
