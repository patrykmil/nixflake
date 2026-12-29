{ inputs, user, ... }:
{
  imports = [ inputs.droidloom.nixosModules.default ];

  services.droidloom = {
    enable = true;
    inherit user;
    gapps = {
      enable = true;
      directory = "/var/lib/droidloom/gapps/49-x86_64";
      dataDirectory = "/var/lib/droidloom/users/1000/data-gapps-test";
    };
  };
}
