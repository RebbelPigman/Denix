{
  description = "Nix flake";

  inputs = {
    # NixOS + every package set (system, Home Manager, wrappers)
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    flake-parts.url = "github:hercules-ci/flake-parts";
    import-tree.url = "github:vic/import-tree";
    wrapper-modules = {
      url = "github:BirdeeHub/nix-wrapper-modules";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Tracks nixos-unstable (master). release-26.05 cannot generate fish
    # completions against fish 4.9 (create_manpage_completions.py moved).
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    plasma-manager = {
      url = "github:nix-community/plasma-manager";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };

    hermes-agent.url = "github:NousResearch/hermes-agent";

    grok-bot = {
      url = "github:jordangarrison/grok-bot-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Page-theme source for qutebrowser Greasemonkey userstyles.
    catppuccin-mocha-userstyles = {
      url = "github:RebbelPigman/catppuccin-mocha-userstyles";
      flake = false;
    };
    catppuccin-userstyles = {
      url = "github:catppuccin/userstyles";
      flake = false;
    };

    # Pinned nixpkgs rev for noctalia-shell v4 recipes (before the v5 C++/TOML rewrite).
    nixpkgs-noctalia-v4 = {
      url = "github:NixOS/nixpkgs/6774f7bc253789b113a4f39285dc0fa100abeacc";
      flake = false;
    };
  };

  outputs = inputs: inputs.flake-parts.lib.mkFlake { inherit inputs; } (inputs.import-tree ./modules);
}
