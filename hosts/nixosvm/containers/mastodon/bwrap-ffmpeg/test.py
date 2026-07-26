import os
import socket
import sys
import subprocess
from pathlib import Path
import shutil
import traceback

os.system("rm -f x1.png x2.png x3 x4 dummy.png x5.mp4 x5.json x6 x6.mp4")

p = subprocess.run(["ffmpeg", "-loglevel", "error", "-f", "lavfi", "-i", "color=red:s=16x16", "-frames:v", "1", "-f", "image2", "-c:v", "png", "x1.png"])
p = subprocess.run(["ffmpeg", "-loglevel", "error", "-f", "lavfi", "-i", "color=red:s=16x16", "-frames:v", "1", "x2.png"])

flags = os.O_WRONLY | os.O_CREAT | os.O_TRUNC
fd = os.open("x3", flags, 0o666)
os.dup2(fd, 104)
#flags = os.O_WRONLY | os.O_CREAT | os.O_TRUNC
#fd = os.open("x4", flags, 0o666)
os.dup2(fd, 105)
#p = subprocess.run(["ffmpeg", "-f", "lavfi", "-i", "color=red:s=16x16", "-frames:v", "1", "-f", "image2", "-c:v", "png", "-update", "1", "-fd", "105", "fd:"], close_fds=False)
#p = subprocess.run(["ffmpeg", "-f", "lavfi", "-i", "color=red:s=16x16", "-frames:v", "1", "-f", "image2", "-c:v", "png", "-update", "1", "-fd", "104", "fd:", "-fd", "105"], close_fds=False)
#p = subprocess.run(["ffmpeg", "-f", "lavfi", "-i", "color=red:s=16x16", "-frames:v", "1", "-f", "image2", "-c:v", "png", "-update", "1", "pipe:x105", "-fd", "104"], close_fds=False)
p = subprocess.run(["ffmpeg", "-f", "lavfi", "-i", "color=red:s=16x16", "-frames:v", "1", "-f", "image2", "-c:v", "png", "-update", "1", "-protocol_opts", "fd=104", "fd:", "-fd", "105", "-loglevel", "fatal"], close_fds=False)
# This one doesn't work, output goes to stdout:
#p = subprocess.run(["ffmpeg", "-f", "lavfi", "-i", "color=red:s=16x16", "-frames:v", "1", "-f", "image2", "-c:v", "png", "-update", "1", "-fd", "104", "fd:", "-fd", "105", "-loglevel", "fatal"], close_fds=False)
print(f"return code: {p.returncode}")

os.system("ffmpeg -f lavfi -i color=red:s=16x16 -frames:v 10 -y x5.mp4 -loglevel fatal")
#os.system("ffprobe -i x5.mp4 -print_format json -show_format -show_streams -show_error -loglevel error </dev/null")

flags = os.O_RDONLY
fd = os.open("x5.mp4", flags)
os.dup2(fd, 106)
DEVNULL = subprocess.DEVNULL
with open("x5.json", "w") as f:
    # all of these work for ffprobe
    #p = subprocess.run("ffprobe -i pipe:106 -print_format json -show_format -show_streams -show_error -loglevel error".split(), timeout=5, stdin=DEVNULL, stdout=f, close_fds=False)
    #p = subprocess.run("ffprobe -i fd: -fd 106 -print_format json -show_format -show_streams -show_error -loglevel error".split(), timeout=5, stdin=DEVNULL, stdout=f, close_fds=False)
    #p = subprocess.run("ffprobe -fd 106 -i fd: -print_format json -show_format -show_streams -show_error -loglevel error".split(), timeout=5, stdin=DEVNULL, stdout=f, close_fds=False)
    # this one works for ffmpeg but not ffprobe -> well, actually -protocol_opts seems to fail for input files, for ffprobe and ffmpeg -> well, not anymore
    #p = subprocess.run("ffprobe -protocol_opts fd=106 -fd 106 -i fd: -print_format json -show_format -show_streams -show_error -loglevel error".split(), timeout=5, stdin=DEVNULL, stdout=f, close_fds=False)
    print(f"return code: {p.returncode}")

flags = os.O_RDONLY
fd = os.open("x5.mp4", flags)
x = os.dup2(fd, 106)
print(repr([fd, x]))

flags = os.O_WRONLY | os.O_CREAT | os.O_TRUNC
fd = os.open("x6", flags, 0o666)
x = os.dup2(fd, 107)
print(repr([fd, x]))

#p = subprocess.run("ffmpeg -i x5.mp4 -y x6.mp4 -loglevel fatal".split(), timeout=5, stdin=DEVNULL, close_fds=False)
# This one doesn't work:
#p = subprocess.run("ffmpeg -protocol_opts fd=106 -fd 106 -i fd: -fd 106 -y -f mp4 x6.mp4 -loglevel error".split(), timeout=5, stdin=DEVNULL, close_fds=False)
# It works if we don't use -protocol_opts for the input file:
#p = subprocess.run("ffmpeg -fd 106 -i fd: -fd 106 -y -f mp4 x6.mp4 -loglevel error".split(), timeout=5, stdin=DEVNULL, close_fds=False)
# so... "-fd 107 fd:" is working here but didn't work before:
#p = subprocess.run("ffmpeg -i x5.mp4 -y -f mp4 -protocol_opts fd=106 -fd 107 fd: -fd 109 -loglevel error".split(), timeout=5, stdin=DEVNULL, close_fds=False)
# This one works, we use 200 for all the ones that are not used:
#p = subprocess.run("ffmpeg -fd 106 -i fd: -fd 200 -y -f mp4 -protocol_opts fd=200 -fd 107 fd: -fd 200 -loglevel error".split(), timeout=5, stdin=DEVNULL, close_fds=False)
#p = subprocess.run("ffmpeg -fd 106 -i fd: -fd 200 -y -f mp4 -fd 107 fd: -fd 200 -loglevel error".split(), timeout=5, stdin=DEVNULL, close_fds=False)
print(f"return code: {p.returncode}")

os.system("ls -lh x1.png x2.png x3 x4 x5.mp4 x5.json x6 x6.mp4 dummy.png")

