final: prev:
let
  name = "mastodon";
  lib = final.lib;
  pkg = prev.${name};
  oldVersion = "4.6.9";
  fixedVersion = "4.6.10";
  #nixpkgs = prev.path;

  nixpkgs = final.fetchFromGitHub {
    owner = "NixOS";
    repo = "nixpkgs";
    # https://github.com/NixOS/nixpkgs/pull/580593
    rev  = "f5e87bd25183d84f2dc805201ad1e16747079a7b";
    hash = "sha256-EVnFVOaNPcpqi7i1zx1LY7i5N/QV7Wv4WxjlfY+eHKM=";
  };

  new = prev.callPackage "${nixpkgs}/pkgs/by-name/ma/mastodon/package.nix" { };
in {
  ${name} =
  #if lib.versionAtLeast pkg.version fixedVersion
  if pkg.version != oldVersion
  then builtins.trace "hotfix not used for ${pkg.name} because it is not ${oldVersion}, fixed in ${fixedVersion}, current version is ${pkg.version}"
       pkg
  else new;
}
