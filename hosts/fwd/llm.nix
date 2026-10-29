{ pkgs, nixpkgs-unstable, ... }:
let
  pkgs-unstable = nixpkgs-unstable.legacyPackages.${pkgs.stdenv.hostPlatform.system};
  #pkgs-for-ollama = pkgs-unstable;
  pkgs-for-ollama = pkgs;
  acceleration = "rocm";
in
{
  services.ollama = rec {
    enable = true;
    #acceleration = "rocm";  # not supported anymore
    #acceleration = false;
    package = if acceleration != false
    then pkgs-for-ollama."ollama-${acceleration}"
    else pkgs-for-ollama.ollama;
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
