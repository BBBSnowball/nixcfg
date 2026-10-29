{ pkgs, nixpkgs-unstable, ... }:
let
  acceleration = "rocm";
  pkgs-unstable = nixpkgs-unstable.legacyPackages.${pkgs.stdenv.hostPlatform.system};

  selectOllama = pkgs: if acceleration != false
    then pkgs."ollama-${acceleration}"
    else pkgs.ollama;

  # often not new enough for newest models
  ollama-stable = selectOllama pkgs;

  # large download because it also uses dependencies from nixpkgs-unstable
  ollama-unstable = selectOllama pkgs-unstable;

  # Use nixpkgs-unstable only for ollama but not its dependencies.
  # -> Same dependencies as stable nixpkgs but we have to build it ourselves.
  ollama-semi-unstable = pkgs.callPackage "${nixpkgs-unstable}/pkgs/by-name/ol/ollama/package.nix" {
    inherit acceleration;
  };
in
{
  services.ollama = rec {
    enable = true;
    #acceleration = "rocm";  # not supported anymore

    #package = ollama-stable;
    #package = ollama-semi-unstable;
    package = ollama-unstable;
  };

  services.nextjs-ollama-llm-ui = {
    enable = true;
  };

  #services.tabby.enable = true;

  environment.systemPackages = with pkgs; [
    nvtopPackages.amd
    radeontop
    amdgpu_top
  ];
}
