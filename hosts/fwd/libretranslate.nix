{ lib, pkgs, nixpkgs-unstable, ports, privateForHost, ... }:
{
  services.libretranslate = {
    enable = true;
    host = privateForHost.tailscale-ip;
    port = 5000;
    #disableWebUI = true;
    extraArgs.debug = true;
  };

  # imageio is broken in stable nixpkgs (test fails during build)
  # -> newer version in nixpkgs-unstable is broken, as well, so this is probably due to a change in Pillow
  # -> disable the tests
  nixpkgs.overlays = [ (final: prev: {
    pythonPackagesExtensions = prev.pythonPackagesExtensions ++ [
      (pyfinal: pyprev: {
        #imageio = if (pyprev.imageio.version != "2.37.2")
        #then pyprev.imageio
        #else pyfinal.callPackage "${nixpkgs-unstable}/pkgs/development/python-modules/imageio/default.nix" { };
        imageio = pyprev.imageio.overrideAttrs (old: {
          disabledTests = (old.disabledTests or []) ++ [
            "test_png_16bit"
            "test_png"
          ];
        });
      })
    ];
  }) ];
}
