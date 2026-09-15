final: prev:
let
  name = "mastodon";
  lib = final.lib;
  pkg = prev.${name};
  oldVersion = "4.6.7";
  fixedVersion = "4.6.8";
  nixpkgs = prev.path;

  new = prev.callPackage "${nixpkgs}/pkgs/by-name/ma/mastodon/package.nix" {
    srcOverride = final.applyPatches {
      src = final.fetchFromGitHub {
        owner = "mastodon";
        repo = "mastodon";
        rev = "v${fixedVersion}";
        hash = "sha256-fDbQunhcpnMnIufEX2oRH9vulsHjtlR95boj0M2O3CQ=";
        passthru = {
          version = fixedVersion;
          yarnHash = "sha256-VlOG91ZuO+1UXTbtwIrYUbqHjmSfPSfLhrf4TxCJqJ0=";
          yarnMissingHashes = "${nixpkgs}/pkgs/by-name/ma/mastodon//missing-hashes.json";
        };
      };
      patches = [ ];
    };
  };
in {
  ${name} =
  #if lib.versionAtLeast pkg.version fixedVersion
  if pkg.version != oldVersion
  then builtins.trace "hotfix not used for ${pkg.name} because it is not ${oldVersion}, fixed in ${fixedVersion}, current version is ${pkg.version}"
       pkg
  else new;
}
