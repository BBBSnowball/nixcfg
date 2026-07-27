# see https://github.com/NixOS/nixpkgs/pull/546314
final: prev:
let
  name = "mastodon";
  lib = final.lib;
  pkg = prev.${name};
  fixedVersion = "4.6.4";

  nixpkgs = final.fetchFromGitHub {
    owner = "NixOS";
    repo = "nixpkgs";
    rev = "bf925919c34bca1b466ad177b30dd569d6f049c0";
    #hash = "sha256-Ng2jTU2ik5gN19FEpKm4yVZWrw4lhV9G5F9u9aPtGc4=";  # This is what we got the first time, for some reason.
    hash = "sha256-Veq5+CXLh090QQQSGg4jJ55g/Tr8nEyLgRAWlYi+mnU=";
  };
in {
  ${name} =
  #if lib.versionAtLeast pkg.version fixedVersion
  if pkg.version != "4.6.3"
  then #builtins.trace "hotfix not used for ${pkg.name} because it is not older than ${fixedVersion}"
       pkg
  else final.callPackage "${nixpkgs}/pkgs/by-name/ma/mastodon/package.nix" {};
}
