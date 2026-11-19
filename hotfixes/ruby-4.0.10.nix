final: prev:
let
  name = "ruby_4_0";
  lib = final.lib;
  pkg = prev.${name};
  oldVersion = "4.0.9";
  fixedVersion = "4.0.10";
  nixpkgs = prev.path;

  new = prev.mkRuby {
    version = prev.mkRubyVersion "4" "0" "10" "";
    hash = "sha256-tT7vM3H6XT47dDQO3NAV8G1diFOWjU5TmlJk/OQe2fE=";
    cargoHash = "sha256-z7NwWc4TaR042hNx0xgRkh/BQEpEJtE53cfrN0qNiE0=";
  };

  chosen =
  #if lib.versionAtLeast pkg.version fixedVersion
  if toString pkg.version.majMin != "4.0"
  then pkg
  else if toString pkg.version != oldVersion
  then builtins.trace "hotfix not used for ${pkg.name} because it is not ${oldVersion}, fixed in ${fixedVersion}, current version is ${pkg.version}"
       pkg
  else new;
in {
  ${name} = chosen;
  #ruby = chosen;
}
