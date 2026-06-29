#!/usr/bin/env python3

import array
import json
import os
import socket
import subprocess
import sys

FD_BASE = 100

USE_BWRAP = os.environ.get("USE_BWRAP", "")

logsocket = socket.socket(socket.AF_UNIX, socket.SOCK_DGRAM)
logsocket.connect("/dev/log")

def log(msg):
    if not isinstance(msg, bytes):
        msg = msg.encode("utf-8")
    logsocket.send(b"<13>ffmpeg-server: " + msg)


def recv_with_fds(sock):
    fds = array.array("i")

    msg, ancdata, flags, addr = sock.recvmsg(
        65536,
        socket.CMSG_LEN(16 * fds.itemsize),
    )

    for level, typ, data in ancdata:
        if level == socket.SOL_SOCKET and typ == socket.SCM_RIGHTS:
            fds.frombytes(data)

    return msg, list(fds)


def main():
    os.dup2(0, 99)
    sock = socket.socket(fileno=99)

    raw, fds = recv_with_fds(sock)
    log(f"received: {repr(fds)}, {repr(raw)}")
    req = json.loads(raw.decode())

    argv = req["argv"]

    # We do some minimal checks here. Nevertheless, we should assume that
    # the client can find ways to let ffmpeg run arbitrary code. The socket
    # must only be available for the Mastodon user.
    if not isinstance(argv, list) or argv[0] not in ["ffmpeg", "ffprobe"]:
        log(f"invalid command line: {repr(argv)}")
        return 1

    log_stderr = True

    # first three FDs are stdin/out/err,
    # remaining are to be mapped to 100 and following
    for i, fd in enumerate(fds):
        if 0 <= i <= 1:
            os.dup2(fd, i)
        elif i == 2:
            if not log_stderr or True:
                os.dup2(fd, i)
        else:
            os.dup2(fd, FD_BASE + i)
        os.close(fd)

    if False:
        dbg = subprocess.check_output(['ls', '-l', '/dev/fd/'], close_fds=False)
        log(b"ls -l /dev/fd:\n" + dbg)

    if USE_BWRAP:
        bwrap = ["bwrap",
                "--ro-bind", "/nix", "/nix",
                "--ro-bind", "/etc", "/etc",
                "--tmpfs", "/run",
                "--proc", "/proc",
                "--unshare-all",
                #"--new-session",
                "--die-with-parent",
                ]

        #for i, fd in enumerate(fds):
        #    if 0 <= i <= 2:
        #        pass
        #    else:
        #        fd = FD_BASE + i
        #        bwrap.extend(["--file", f"{fd}", f"/dev/fd/{fd}"])

        argv = bwrap + argv
        log(f"running: {repr(argv)}")

    if log_stderr:
        proc = subprocess.Popen(argv, close_fds=False, stderr=subprocess.PIPE)
        while True:
            data = proc.stderr.readline(1024)
            if not data:
                break
            sys.stderr.buffer.write(data)
            sys.stderr.flush()
            logsocket.send(b"<13>ffmpeg-server: stderr: " + data)
        proc.wait()
    else:
        proc = subprocess.run(
            argv,
            close_fds=False,
        )

    sock.send(b"%d\n" % proc.returncode)
    log(f"exit code: {proc.returncode}")

def main_debug():
    try:
        os.unlink("debug.sock")
    except FileNotFoundError:
        pass

    sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    os.umask(0o077)
    sock.bind("debug.sock")
    sock.listen(128)

    print(f"[debug] listening on ./debug.sock", file=sys.stderr)

    try:
        while True:
            conn, _ = sock.accept()
            fd = conn.fileno()

            os.set_inheritable(fd, True)
            subprocess.Popen(
                [sys.executable, __file__],
                stdin=fd,
                stdout=fd,
                stderr=sys.stderr,
                close_fds=False,
            )
    finally:
        sock.close()
        os.unlink("debug.sock")

if __name__ == "__main__":
    if "--debug" in sys.argv:
        main_debug()
    else:
        main()
