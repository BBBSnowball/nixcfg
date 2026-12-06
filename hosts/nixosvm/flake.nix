{
  #inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
  #inputs.nixpkgs-small.url = "github:NixOS/nixpkgs/nixos-26.11-small";
  inputs.nixpkgs.url = "https://channels.nixos.org/nixos-26.11/nixexprs.tar.xz";
  inputs.nixpkgs-small.url = "https://channels.nixos.org/nixos-26.11-small/nixexprs.tar.xz";
  #inputs.flake-compat.url = "github:edolstra/flake-compat";
  #inputs.flake-compat.flake = false;
  inputs.flake-compat.follows = "routeromen/flake-compat";
  inputs.routeromen.url = "github:BBBSnowball/nixcfg";
  inputs.routeromen.inputs.nixpkgs.follows = "nixpkgs";
  inputs.nixpkgs-24-05.url = "github:NixOS/nixpkgs/nixos-24.05";
  inputs.flohmarkt.url = "git+https://codeberg.org/snowball/flohmarkt?ref=refs/tags/0.16.1";
  inputs.nixpkgs-elasticsearch.url = "github:NixOS/nixpkgs/25f538306313eae3927264466c70d7001dcea1df";
  inputs.nixpkgs-discourse.url = "github:NixOS/nixpkgs/e8210c649915deed7080033cdbabcc19e40bb899";

  # Magpie needs Python 2.7 and some packages for that are marked broken on newer nixpkgs.
  inputs.nixpkgs-notes.url = "github:NixOS/nixpkgs/da7f4c4842520167f65c20ad75ecdbd14e27ae91";
  # selfoss is completely broken (argument names have changed in PHP 7 but also it doesn't find its own properties on its view object)
  inputs.nixpkgs-rss.url = "github:NixOS/nixpkgs/da7f4c4842520167f65c20ad75ecdbd14e27ae91";

  outputs = { self, nixpkgs, routeromen, ... }@flakeInputs:
  (routeromen.lib.mkFlakeForHostConfig "nixosvm" "x86_64-linux" ./main.nix flakeInputs) // {
    nixosModules = {
      container-common = self.lib.withFlakeInputs ./container-common.nix;
    };
    apps.x86_64-linux.update-wordpress = let
      lib = nixpkgs.lib;
      pkgs = nixpkgs.legacyPackages.x86_64-linux;
      program = (pkgs.writeShellScript "update-wordpress" ''
        export PATH=${lib.makeBinPath (with pkgs; [coreutils jq wp4nix sudo bash which])}
        export WP_VERSION='${pkgs.wordpress.version}'
        # run with bash to skip nix-shell shebang
        bash ${self}/containers/wordpress/generate.sh
      '').outPath;
    in { type = "app"; inherit program; };
  };
}
