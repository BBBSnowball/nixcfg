from tempfile import TemporaryDirectory
from unittest import TestCase
import os
import shutil
import subprocess
import shlex
import json
from contextlib import contextmanager

import client
from client import ffmpeg_client
client.log = print

@contextmanager
def redirect_stdout(target="stdout.txt"):
    flags = os.O_WRONLY | os.O_CREAT | os.O_TRUNC
    fd = os.open(target, flags, 0o666)
    old = os.dup(1)
    try:
        os.dup2(fd, 1)
        yield None
    finally:
        os.dup2(old, 1)
        os.close(old)
        os.close(fd)

@contextmanager
def without_stdin():
    flags = os.O_RDONLY
    fd = os.open("/dev/null", flags)
    old = os.dup(0)
    try:
        os.dup2(fd, 0)
        yield None
    finally:
        os.dup2(old, 0)
        os.close(old)
        os.close(fd)

class SandboxTests(TestCase):
    def setUp(self):
        # make a temporary directory for each test case
        self.temp_dir = temp_dir = self.enterContext(TemporaryDirectory())
        #print(repr(temp_dir))
        os.chdir(temp_dir)

    def runcmd(self, cmd):
        if isinstance(cmd, str):
            cmd = shlex.split(cmd)
        subprocess.run(cmd, cwd=self.temp_dir, check=True)

    def ffmpeg_client(self, cmd, socket_path="*bwrap*", strace=None):
        if isinstance(cmd, str):
            cmd = shlex.split(cmd)
        code = ffmpeg_client(cmd, allow_fallback=False, socket_path=socket_path, timeout=5, strace=strace)
        self.assertEqual(code, 0, "exit code of ffmpeg")

    def compare_ffmpeg(self, cmdline, ext, socket_path="*bwrap*", strace=None):
        path1 = "direct" + ext
        path2 = "client" + ext

        self.runcmd(cmdline.replace("%out", path1))
        self.ffmpeg_client(cmdline.replace("%out", path2), socket_path=socket_path, strace=strace)

        #self.runcmd(["cmp", path1, path2])
        p = subprocess.run(["cmp", path1, path2], cwd=self.temp_dir)
        if p.returncode != 0:
            os.system(f"ffprobe -i {path1} -print_format json -show_format -show_streams -show_error -loglevel error >direct.json")
            os.system(f"ffprobe -i {path2} -print_format json -show_format -show_streams -show_error -loglevel error >client.json")
            os.system("diff -u direct.json client.json")
            self.fail("output files are different, see above")

    def test_generate_png_direct(self):
        #ffmpeg_client("ffmpeg -loglevel error -f lavfi -i color=red:s=16x16 -frames:v 1 -y x1.png".split(), allow_fallback=False, socket_path=None)
        #subprocess.run(["ffmpeg", "-loglevel", "error", "-f", "lavfi", "-i", "color=red:s=16x16", "-frames:v", "1", "x2.png"], cwd=temp_dir, check=True)
        #subprocess.run("cmp x1.png x2.png".split(), cwd=temp_dir, check=True)
        self.compare_ffmpeg("ffmpeg -loglevel error -f lavfi -i color=red:s=16x16 -frames:v 1 -y %out", ".png", socket_path=None)

    def test_generate_png_bwrap(self):
        self.compare_ffmpeg("ffmpeg -loglevel error -f lavfi -i color=red:s=16x16 -frames:v 1 -y %out", ".png", socket_path="*bwrap*")

    def make_simple_video(self, path):
        #self.runcmd(f"ffmpeg -f lavfi -i color=red:s=16x16 -frames:v 1 -y {path} -loglevel fatal")

        # generate file with multiple frames because some commands with image output need more care for that case
        self.runcmd(f"ffmpeg -f lavfi -i testsrc=size=16x16:rate=30:duration=2 -y {path} -loglevel fatal")

    def make_simple_video2(self, path):
        self.runcmd("ffmpeg -loglevel fatal"
                    + " -f lavfi -i testsrc=duration=30:size=16x16:rate=30:duration=2"
          + " -f lavfi -i sine=frequency=1000:duration=2"
          + " -shortest"
          + f" -y {path}")

    def test_ffprobe_json(self):
        self.make_simple_video("simple.mp4")

        with redirect_stdout("stdout.txt"):
            self.ffmpeg_client("ffprobe -i simple.mp4 -print_format json -show_format -show_streams -show_error -loglevel error")

        #self.runcmd("cat stdout.txt")

        with open("stdout.txt", "r") as f:
            j = json.load(f)
        self.assertEqual(j["streams"][0]["codec_name"], "h264")
        self.assertEqual(j["streams"][0]["nb_frames"], "60")

    def test_simple_pass_through(self):
        self.make_simple_video("simple.mp4")
        self.compare_ffmpeg("ffmpeg -i simple.mp4 -y %out -loglevel fatal", ".mp4")

    def test_generate_thumbnail(self):
        self.make_simple_video("simple.mp4")
        self.compare_ffmpeg("ffmpeg -nostdin -ss 0 -i simple.mp4 -loglevel error"
                            + " -vf scale=\"min(640\\\\, iw):min(640\\\\, ih)\":force_original_aspect_ratio=decrease"
                            + " -f image2 -vframes 1 -y %out",
                            ".png")

    def test_copy_video(self):
        self.make_simple_video("simple.mp4")

        # `-nostdin` means that it won't do interaction on stdin but it can still be used as an input file.
        # We don't want to use it as an input file but it seems to happen anyway.

        # The issue seems to be faststart. It sets FF_MOV_FLAG_FASTSTART. It will use avio_seek to rewrite the
        # mov header after writing the file. You can see the difference with test3.sh after the line
        # "Starting second pass: moving the moov atom to the beginning of the file". The statistics for
        # AVIOContext are different.
        #
        # Does it close and reopen the file but accidentally use stdin after that..? -> No, it should use lseek.
        #
        # strace: dup(103) returns 5. We lseek on 5 several times. After log output "second pass", we dup(0),
        # which returns 6. We lseek 5 and read 6. Then we close 6 and write lseek+write some data to 5.
        # -> New guess: It reads data from stdin instead of the output file.
        # -> ff_format_shift_data: calls io_open on the url.
        # -> Does it help if we don't open it as WRONLY?

        with without_stdin():
            #self.compare_ffmpeg("ffmpeg -nostdin -i simple.mp4 -loglevel error -map_metadata -1 -movflags faststart -c:v copy -c:a copy -y %out -loglevel debug", ".mp4")
            #self.compare_ffmpeg("ffmpeg -nostdin -i simple.mp4 -loglevel error -map_metadata -1 -movflags faststart -c:v copy -c:a copy -f null -", ".mp4")
            #self.compare_ffmpeg("ffmpeg -nostdin -f lavfi -i testsrc=size=16x16:rate=30:duration=2 -loglevel error -map_metadata -1 -movflags faststart -c:v copy -c:a copy -y %out", ".mp4")

            # debug allows us to look for "second pass" in the strace file. No bwrap because we want to access /tmp.
            #self.compare_ffmpeg("ffmpeg -nostdin -f lavfi -i testsrc=size=16x16:rate=30:duration=2 -loglevel debug -map_metadata -1 -movflags faststart -y %out", ".mp4", strace="strace -o /tmp/x2", socket_path=None)

            #self.compare_ffmpeg("ffmpeg -nostdin -f lavfi -i testsrc=size=16x16:rate=30:duration=2 -loglevel error -map_metadata -1 -movflags faststart -y %out", ".mp4")
            pass

        self.compare_ffmpeg("ffmpeg -nostdin -i simple.mp4 -loglevel error -map_metadata -1 -movflags faststart -c:v copy -c:a copy -y %out", ".mp4")

    def test_copy_video2(self):
        self.make_simple_video2("simple2.mp4")
        self.compare_ffmpeg("ffmpeg -nostdin -i simple2.mp4 -loglevel error -map_metadata -1 -movflags faststart -c:v copy -c:a copy -y %out", ".mp4")

