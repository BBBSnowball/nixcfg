{ pkgs ? import <nixpkgs> {} }:
with pkgs;
mkShell {
  packages = [
    bubblewrap python3
    #ffmpeg-headless
    ffmpeg
  ];

  shellHook = ''
    export FFMPEG_SANDBOX_SOCKET=./debug.sock
    echo 'Run: python3 server.py --debug'
    echo 'Run: chmod 600 ~/x.jpg'
    echo 'Run: ./ffprobe -i ~/x.jpg -print_format json -show_format -show_streams -show_error -loglevel fatal -loglevel error'
    echo 'Run: ./ffmpeg -nostdin -i ~/x.mp4 -loglevel error -map_metadata -1 -movflags faststart -c:v copy -c:a copy -y ~/x-out.mp4"]'
    echo 'Run: ./ffmpeg -nostdin -ss 0 -i ~/x.mp4 -loglevel error -vf scale="min(640\\\\, iw):min(640\\\\, ih)":force_original_aspect_ratio=decrease -f image2 -vframes 1 -y ~/x-out.png'
    echo ""
    echo 'python3 -m unittest test2 -v'
  '';
}
