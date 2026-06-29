{ pkgs ? import <nixpkgs> {} }:
with pkgs;
mkShell {
  packages = [
    bubblewrap python3 ffmpeg-headless
  ];

  shellHook = ''
    export FFMPEG_SANDBOX_SOCKET=./debug.sock
    echo 'Run: python3 server.py --debug'
    echo 'Run: chmod 600 /root/x.jpg'
    echo 'Run: ./ffprobe -i /root/x.jpg -print_format json -show_format -show_streams -show_error -loglevel fatal -loglevel error'
  '';
}
