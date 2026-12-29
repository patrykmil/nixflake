{ inputs, ... }:
{
  imports = [ inputs.droidloom.homeManagerModules.default ];

  programs.droidloom = {
    enable = true;
    enableFcitx5 = true;
  };
}
