{ lib, pkgs, ... }:
let
  wrap = pkgs: pkg: let
    inherit (pkgs) lib;
  in pkgs.runCommand "ffmpeg-bwrapped-${pkg.version}" {} ''
    mkdir -p $out/bin
    for x in ffmpeg ffprobe ; do
      ln -s ${lib.getExe' pkg ""}$x $out/bin/$x-unwrapped
      substitute ${./bwrap-ffmpeg.sh} $out/bin/$x \
        --subst-var-by ffmpeg ${lib.getExe' pkg ""} \
        --subst-var-by exe $x \
        --subst-var-by logger ${lib.getExe' pkgs.util-linux "logger"} \
        --subst-var-by bash ${pkgs.runtimeShell} \
        --subst-var-by bwrap ${lib.getExe' pkgs.bubblewrap "bwrap"}
      chmod +x $out/bin/$x
    done
  '';
in
{
  nixpkgs.overlays = [ (final: prev: {
    ffmpeg-headless = wrap final prev.ffmpeg-headless;
  }) ];

  environment.etc.debug-ffmpeg.source = pkgs.ffmpeg-headless;
}
