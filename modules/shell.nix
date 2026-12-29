{
  config,
  pkgs,
  hostName,
  hostClass,
  ...
}:
let
  flakeDir = "${config.home.homeDirectory}/flakes";
  buildHost = "ptrk@dt0";
in
{
  programs.fish = {
    enable = true;
    shellAliases = {
      his = "history | tac";

      cc = "clear";

      e = "eza --icons=always -a -l --git -B";
      es = "eza --icons=always -a -l --git -B --total-size";
      et = "eza --icons=auto -T -L=4 -a -l --git -B --no-filesize --no-permissions --octal-permissions --no-user --no-time --git-ignore";

      rt = "trash put";
      restore = "trash list | tac | fzf --multi | awk '{$1=$1;print}' | rev | cut -d ' ' -f1 | rev | xargs trash restore --match=exact --force";
      remove = "trash list | tac | fzf --multi | awk '{$1=$1;print}' | rev | cut -d ' ' -f1 | rev | xargs trash empty --match=exact --force";
      emptytrash = "trash empty";

      sswitch = "sudo nixos-rebuild switch --flake ${flakeDir}#${hostName}";
      stest = "sudo nixos-rebuild test --flake ${flakeDir}#${hostName}";
      sboot = "sudo nixos-rebuild boot --flake ${flakeDir}#${hostName}";
      hswitch = "home-manager switch -b backup --flake ${flakeDir}#${hostName}";
    }
    // (
      if hostClass != "desktop" then
        {
          rsswitch = "sudo nixos-rebuild switch --flake ${flakeDir}#${hostName} --build-host ${buildHost}";
          rhswitch = "home-manager switch -b backup --flake ${flakeDir}#${hostName} --builders 'ssh://${buildHost}' -j 0";
        }
      else
        { }
    );
    functions = {
      fish_greeting = "";

      fish_user_key_bindings = ''
        bind \ch __help_current_command
      '';

      __help_current_command = ''
        set -l cmd (commandline)
        if test -z "$cmd"
          return
        end

        commandline ""
        echo
        eval "$cmd --help"
        commandline "$cmd"
        commandline -f repaint
      '';
    };
  };
  # // (
  #   if hostClass == "desktop" then { shellInit = "devenv hook fish | source"; } else { shellInit = ""; }
  # );

  programs.fzf = {
    enable = true;
    enableFishIntegration = true;
  };

  programs.zoxide = {
    enable = true;
    enableFishIntegration = true;
  };

  programs.btop = {
    enable = true;
    settings = {
      graph_symbol = "block";
    };
  };

  programs.eza = {
    enable = true;
    enableFishIntegration = true;
  };

  programs.bat.enable = true;

  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
    config = {
      warn_timeout = 0;
      hide_env_diffs = true;
      log_filter = "^(un)?loading";
    };
  };
}
