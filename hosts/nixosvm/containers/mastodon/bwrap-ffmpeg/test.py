import os
import socket
import sys
import subprocess
from pathlib import Path
import shutil
import traceback

os.system("rm -f x1.png x2.png x3 x4 dummy.png")

p = subprocess.run(["ffmpeg", "-loglevel", "error", "-f", "lavfi", "-i", "color=red:s=16x16", "-frames:v", "1", "-f", "image2", "-c:v", "png", "x1.png"])
p = subprocess.run(["ffmpeg", "-loglevel", "error", "-f", "lavfi", "-i", "color=red:s=16x16", "-frames:v", "1", "x2.png"])

flags = os.O_WRONLY | os.O_CREAT | os.O_TRUNC
fd = os.open("x3", flags, 0o666)
os.dup2(fd, 104)
flags = os.O_WRONLY | os.O_CREAT | os.O_TRUNC
fd = os.open("x4", flags, 0o666)
os.dup2(fd, 105)
#p = subprocess.run(["ffmpeg", "-f", "lavfi", "-i", "color=red:s=16x16", "-frames:v", "1", "-f", "image2", "-c:v", "png", "-update", "1", "-fd", "105", "fd:"], close_fds=False)
#p = subprocess.run(["ffmpeg", "-f", "lavfi", "-i", "color=red:s=16x16", "-frames:v", "1", "-f", "image2", "-c:v", "png", "-update", "1", "-fd", "104", "fd:", "-fd", "105"], close_fds=False)
#p = subprocess.run(["ffmpeg", "-f", "lavfi", "-i", "color=red:s=16x16", "-frames:v", "1", "-f", "image2", "-c:v", "png", "-update", "1", "pipe:x105", "-fd", "104"], close_fds=False)
p = subprocess.run(["ffmpeg", "-f", "lavfi", "-i", "color=red:s=16x16", "-frames:v", "1", "-f", "image2", "-c:v", "png", "-update", "1", "-protocol_opts", "fd=104", "fd:", "-fd", "105"], close_fds=False)
print(f"return code: {p.returncode}")
os.system("ls -lh x1.png x2.png x3 x4 dummy.png")

