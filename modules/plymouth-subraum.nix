{ lib, pkgs, routeromen, ... }:
let
  theme = "subraum";
  inherit (pkgs.stdenv.hostPlatform) system;
  themePkg = routeromen.packages.${system}."plymouth-${theme}";

  onlyBeforeNixOS_26_11 = lib.mkIf (lib.versionOlder lib.version "26.11");
in
{
  config.boot.plymouth = {
    enable = true;
    themePackages = [ themePkg ];
    inherit theme;
  };
  config.boot.initrd.systemd.enable = onlyBeforeNixOS_26_11 true;
}
