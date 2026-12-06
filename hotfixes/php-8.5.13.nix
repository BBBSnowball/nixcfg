final: prev:
let
  #name = "php84";
  lib = final.lib;
  nixpkgs = prev.path;

  inherit (final.callPackage ./helpers/php-from-nixpkgs-default.nix {}) mkPhp;

  mkNoFix = name: fixedVersion:
  let pkg = prev.${name}; in
  if lib.versionAtLeast pkg.version fixedVersion
  then pkg
  else throw "${name} is used, it will need a patch";

  mkFix = { name, version, hash ? "" }: let
    pkg = prev.${name};
    fixedVersion = version;

    # might not update everything, I think
    # -> Yes, derivation is different from the other one.
    #new = prev.${name}.override {
    #  version = fixedVersion;
    #  inherit hash;
    #};

    new = mkPhp {
      version = fixedVersion;
      inherit hash;
    };

    chosen =
    if lib.versionAtLeast pkg.version fixedVersion
    then builtins.trace "hotfix not used for ${pkg.name}, fixed in ${fixedVersion}, current version is ${pkg.version}"
         pkg
    else new;
  in chosen;
in {
  #php = chosen;  # not necessary

  php82 = mkNoFix "php82" "8.2.36";

  php83 = mkFix {
    name = "php83";
    version = "8.3.37";
    hash = "sha256-eDe0PNThjbXerCHubwCGbkd5pwXy5U+uqDyKbPVv0dg=";
  };
  php84 = mkFix {
    name = "php84";
    version = "8.4.28";
    hash = "sha256-sjqhvlt0YprWJP0BNlwOTfbYh4RzmD8zc0lDPvNJwfc=";
  };
  php85 = mkNoFix "php85" "8.5.13";

  inherit mkPhp;
}
