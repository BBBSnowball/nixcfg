{
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";
  inputs.nixpkgs-unstable.url = "github:NixOS/nixpkgs";
  #inputs.nixpkgs-ollama.url = "github:NixOS/nixpkgs";
  inputs.nixpkgs-mongodb.url = "github:NixOS/nixpkgs/08d3a97586f6b6343b3b5e799980773629432610";
  inputs.routeromen.url = "github:BBBSnowball/nixcfg";
  inputs.routeromen.inputs.nixpkgs.follows = "nixpkgs";
  inputs.flake-registry.url = "github:NixOS/flake-registry";
  inputs.flake-registry.flake = false;
  inputs.nixos-hardware.url = "github:NixOS/nixos-hardware";
  inputs.nixos-hardware.inputs.nixpkgs.follows = "nixpkgs";
  inputs.lanzaboote.url = "github:nix-community/lanzaboote/v1.2.0";
  inputs.lanzaboote.inputs.nixpkgs.follows = "nixpkgs";

  outputs = { self, nixpkgs, routeromen, ... }@flakeInputs:
    routeromen.lib.mkFlakeForHostConfig "fwd" "x86_64-linux" ./main.nix flakeInputs;
}
