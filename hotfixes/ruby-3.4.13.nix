final: prev:
let
  name = "ruby_3_4";
  lib = final.lib;
  pkg = prev.${name};
  oldVersion = "3.4.12";
  fixedVersion = "3.4.13";
  nixpkgs = prev.path;

  new = prev.mkRuby {
    version = prev.mkRubyVersion "3" "4" "13" "";
    hash = "sha256-0NO/PdjCJKPDt+zYFqDxssvPT4e1r8vb6R0/7xd/NRo=";
    cargoHash = "sha256-5Tp8Kth0yO89/LIcU8K01z6DdZRr8MAA0DPKqDEjIt0=";
  };

  chosen =
  #if lib.versionAtLeast pkg.version fixedVersion
  if toString pkg.version.majMin != "3.4"
  then pkg
  else if toString pkg.version != oldVersion
  then builtins.trace "hotfix not used for ${pkg.name} because it is not ${oldVersion}, fixed in ${fixedVersion}, current version is ${pkg.version}"
       pkg
  else new;
in {
  ${name} = chosen;
  #ruby = chosen;  # not necessary
}
