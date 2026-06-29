#!/usr/bin/env python3

import array
import json
import os
import socket
import sys

SOCKET = os.environ.get("FFMPEG_SANDBOX_SOCKET", "/run/ffmpeg-sandbox.sock")
FD_BASE = 100

logsocket = socket.socket(socket.AF_UNIX, socket.SOCK_DGRAM)
logsocket.connect("/dev/log")

def log(msg):
    logsocket.send(b"<13>ffmpeg-client: " + msg.encode("utf-8"))

def send_fds(sock, fds, filenames, message):
    payload = json.dumps(message).encode() + b"\n"

    anc = []
    if fds:
        anc = [(
            socket.SOL_SOCKET,
            socket.SCM_RIGHTS,
            array.array("i", fds),
        )]

    log(f"sending: {repr(fds)}, {repr(filenames)}, {repr(payload)}")
    sock.sendmsg([payload], anc)


argv = []
fds = []
argv.append(os.path.basename(sys.argv[0]))
fds.extend([0, 1, 2])
filenames = ["in*", "out*", "err*"]

prev = ""
for arg in sys.argv[1:]:
    if prev == "-i":
        fd = os.open(arg, os.O_RDONLY)
        remote_fd = FD_BASE + len(fds)
        fds.append(fd)
        filenames.append(arg)
        #arg = f"/dev/fd/{remote_fd}"
        argv.insert(-1, "-fd")
        argv.insert(-1, f"{remote_fd}")
        arg = "fd:"

    elif prev == "-y":
        flags = os.O_WRONLY | os.O_CREAT | os.O_TRUNC
        fd = os.open(arg, flags, 0o666)
        remote_fd = FD_BASE + len(fds)
        fds.append(fd)
        filenames.append(arg)
        #arg = f"/dev/fd/{remote_fd}"
        argv.insert(-1, "-fd")
        argv.insert(-1, f"{remote_fd}")
        arg = "fd:"

    elif prev == "-loglevel" and arg == "fatal":
        arg = "error"

    argv.append(arg)
    prev = arg

msg = {
    "argv": argv,
}

sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
sock.connect(SOCKET)

send_fds(sock, fds, filenames, msg)

for fd in fds:
    if fd > 2:
        os.close(fd)

data = sock.recv(65536)
log(f"received: {repr(data)}")
sys.exit(int(data))

