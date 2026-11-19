final: prev:
let
  name = "ruby_3_3";
  lib = final.lib;
  pkg = prev.${name};
  oldVersion = "3.3.13";
  fixedVersion = "3.3.14";
  nixpkgs = prev.path;

  new = prev.mkRuby {
    version = prev.mkRubyVersion "3" "3" "14" "";
    hash = "sha256-0EOO4pGwysr5fHpx30yTnX8yZcjC0bj/4nMR9x/GgLA=";
    cargoHash = "sha256-xE7Cv+NVmOHOlXa/Mg72CTSaZRb72lOja98JBvxPvSs=";
  };
in {
  ${name} =
  #if lib.versionAtLeast pkg.version fixedVersion
  if toString pkg.version.majMin != "3.3"
  then pkg
  else if toString pkg.version != oldVersion
  then builtins.trace "hotfix not used for ${pkg.name} because it is not ${oldVersion}, fixed in ${fixedVersion}, current version is ${pkg.version}"
       pkg
  else new;
}
