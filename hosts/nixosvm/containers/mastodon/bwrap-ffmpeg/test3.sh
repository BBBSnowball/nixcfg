loglevel=debug
ffmpeg -nostdin -f lavfi -i testsrc=size=16x16:rate=30:duration=2 -loglevel $loglevel -map_metadata -1 -movflags faststart -y x.mp4 2>a
#ffmpeg -nostdin -f lavfi -i testsrc=size=16x16:rate=30:duration=2 -loglevel $loglevel -map_metadata -1 -movflags faststart -f mp4 -y x
#timeout 3 strace -o x2 ffmpeg -nostdin -f lavfi -i testsrc=size=16x16:rate=30:duration=2 -loglevel $loglevel -map_metadata -1 -movflags faststart -f mp4 -y fd: >x </dev/null 2>b
#timeout 3 strace -o x2 ffmpeg -nostdin -f lavfi -i testsrc=size=16x16:rate=30:duration=2 -loglevel $loglevel -map_metadata -1 -movflags faststart -f mp4 -y -fd 103 fd: -fd 103 103>x </dev/null 2>b
timeout 3 strace -o x2 ffmpeg -nostdin -f lavfi -i testsrc=size=16x16:rate=30:duration=2 -loglevel $loglevel -map_metadata -1 -movflags faststart -f mp4 -y -fd 103 fd: -fd 103 103>x <x 2>b
if cmp x.mp4 x ; then
  echo "Files are the same. Good."
else
  sed -i 's/@ 0x[0-9a-fA-F]*/@ 0x../g' a b
  diff -u a b

  ffprobe -loglevel fatal -show_format -show_streams x.mp4 >a.json
  ffprobe -loglevel fatal -show_format -show_streams x >b.json
  diff -u {a,b}.json
fi

