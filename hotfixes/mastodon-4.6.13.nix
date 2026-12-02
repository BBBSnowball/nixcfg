final: prev:
let
  name = "mastodon";
  lib = final.lib;
  pkg = prev.${name};
  oldVersion = "4.6.12";
  fixedVersion = "4.6.13";

  nixpkgs = final.fetchFromGitHub {
    owner = "NixOS";
    repo = "nixpkgs";
    # https://github.com/NixOS/nixpkgs/pull/596706
    rev  = "74ac19642a4908d0e185c31099c4a86812eaa8cd";
    hash = "sha256-bE5Jyu5ODJp/ca/kEzlgsHelnSyuVcpyc0EUo8E9hfo=";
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
