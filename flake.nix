{
  description = "Skibidi";

  inputs = {

    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.05";
    nixpkgs-unstable.url = "github:nixos/nixpkgs/nixos-unstable";
    nixpkgs-master.url = "github:nixos/nixpkgs/master";

    home-manager = {
      url = "github:nix-community/home-manager/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # zen-browser = {
    #   url = "github:youwen5/zen-browser-flake";
    # };

    helium = {
      url = "github:amaanq/helium-flake";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    waydroid-script = {
      url = "github:casualsnek/waydroid_script";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    droidloom = {
      url = "github:patrykmil/droidloom-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # sops-nix = {
    #   url = "github:Mic92/sops-nix";
    #   inputs.nixpkgs.follows = "nixpkgs";
    # };

    gloview = {
      url = "github:fedsfarm/gloview";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    hyprland-scroll-overview = {
      url = "github:yayuuu/hyprland-scroll-overview";
      flake = false;
    };

    omarchy-titlebars = {
      url = "github:omacom/omarchy-hyprland-titlebars";
      flake = false;
    };

    noctalia.url = "github:noctalia-dev/noctalia/cachix";
    umbriel.url = "github:noctalia-dev/umbriel/cachix";
    luciole.url = "github:noctalia-dev/luciole/cachix";

    groups-plugin = {
      url = "github:patrykmil/noctalia-hyprland-workspace-group-plugin";
      flake = false;
    };

    monitors-plugin = {
      url = "github:patrykmil/noctalia-hyprsunset-monitors-plugin";
      flake = false;
    };

    llm-agents.url = "github:numtide/llm-agents.nix";

    # hermes-agent.url = "github:NousResearch/hermes-agent";

    darkline.url = "github:patrykmil/darkline-flake";

    deadlock-mod-manager.url = "github:deadlock-mod-manager/deadlock-mod-manager";

    agenix = {
      url = "github:ryantm/agenix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

  };

  outputs =
    {
      self,
      nixpkgs,
      nixpkgs-unstable,
      nixpkgs-master,
      home-manager,
      # sops-nix,
      ...
    }@inputs:

    let
      hostSystem = "x86_64-linux";
      user = "ptrk";
      homeStateVersion = "25.11";

      monitors = import ./vars/monitors.nix;

      pkgs-unstable = import nixpkgs-unstable {
        system = hostSystem;
        config.allowUnfree = true;
      };

      pkgs-master = import nixpkgs-master {
        system = hostSystem;
        config.allowUnfree = true;
      };

      hosts = {
        dt0 = "desktop";
        lt0 = "laptop";
        lt1 = "laptop";
      };

      hostArgs =
        host:
        let
          hostClass = hosts.${host};
        in
        {
          inherit
            inputs
            homeStateVersion
            user
            monitors
            pkgs-unstable
            pkgs-master
            ;
          system = hostSystem;
          hostName = host;
          inherit hostClass;
          hostMonitors = monitors.${hostClass};
        };

      mkNixosConfig =
        host: configPath:
        nixpkgs.lib.nixosSystem {
          system = hostSystem;
          specialArgs = hostArgs host;
          modules = [ configPath ];
        };

      mkHomeConfig =
        host:
        home-manager.lib.homeManagerConfiguration {
          pkgs = import nixpkgs {
            system = hostSystem;
            config.allowUnfree = true;
          };
          extraSpecialArgs = hostArgs host;
          modules = [ ./home.nix ];
        };
    in

    {
      nixosConfigurations = nixpkgs.lib.genAttrs (builtins.attrNames hosts) (
        host: mkNixosConfig host ./configuration.nix
      );

      homeConfigurations = nixpkgs.lib.genAttrs (builtins.attrNames hosts) mkHomeConfig;
    };
}
