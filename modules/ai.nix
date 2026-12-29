{
  config,
  inputs,
  pkgs,
  hostClass,
  ...
}:
let
  flakeDir = "${config.home.homeDirectory}/flakes";
  agents = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system};
  # llm-agents ships v2 as opencode2; keep the existing `opencode` command.
  opencode = pkgs.writeShellScriptBin "opencode" ''exec ${agents.opencode2}/bin/opencode2 "$@"'';
in
{
  home.packages =
    let
      common = [ opencode ];

      hostSpecific = {
        desktop = with agents; [
          t3code
          t3code-desktop
          antigravity-cli
          zcode
          opencode2-desktop
        ];
        laptop = [ ];
      };
    in
    common ++ (hostSpecific.${hostClass} or [ ]);

  xdg.configFile."opencode/tui.jsonc".source =
    config.lib.file.mkOutOfStoreSymlink "${flakeDir}/modules/opencode/tui.jsonc";

  xdg.configFile."opencode/cli.json".source =
    config.lib.file.mkOutOfStoreSymlink "${flakeDir}/modules/opencode/cli.json";

  xdg.configFile."opencode/opencode.jsonc".source =
    config.lib.file.mkOutOfStoreSymlink "${flakeDir}/modules/opencode/opencode.jsonc";
}
