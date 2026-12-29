{ hostClass, ... }:
{
  imports =
    let
      mod = path: ./modules + ("/" + path);

      common = map mod [
        "hyprland/hyprland-hm.nix"
        # "hypridle.nix"
        # "hyprpaper.nix"
        "vicinae/vicinae.nix"
        # "waybar/waybar.nix"
        # "notifications.nix"
        "noctalia/noctalia-hm.nix"
        "luciole/luciole-hm.nix"

        "wezterm/wezterm-hm.nix"
        "shell.nix"
        "helix.nix"
        "agenix.nix"
        "git.nix"
        "jj.nix"
        "ai.nix"
        "vscode/vscode.nix"

        "scripts/script-modules.nix"
        "webapps.nix"
        "appearance.nix"
        "defaults.nix"
      ];

      hostSpecific = {
        desktop = map mod [
          "umbriel/umbriel-hm.nix"
          # "droidloom/droidloom-hm.nix"
          # "hermes.nix"
        ];
        laptop = map mod [ ];
      };
    in
    common ++ (hostSpecific.${hostClass} or [ ]);
}
