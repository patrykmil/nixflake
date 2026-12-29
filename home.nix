{ homeStateVersion, user, inputs, ... }:
{
  imports = [
    inputs.agenix.homeManagerModules.default
    ./home-packages.nix
    ./home-modules.nix
  ];

  news.display = "silent";

  home = {
    username = user;
    homeDirectory = "/home/${user}";
    stateVersion = homeStateVersion;
  };
}
