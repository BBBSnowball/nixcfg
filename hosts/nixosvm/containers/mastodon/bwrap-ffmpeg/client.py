#!/usr/bin/env python3

import array
import json
import os
import socket
import sys
import subprocess
from pathlib import Path
import shutil
import traceback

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

    log(f"ffmpeg: sending: {repr(fds)}, {repr(filenames)}, {repr(payload)}")
    sock.sendmsg([payload], anc)

# from app/models/media_attachment.rb:
#IMAGE_FILE_EXTENSIONS = %w(.jpg .jpeg .png .gif .webp .heic .heif .avif).freeze
#VIDEO_FILE_EXTENSIONS = %w(.webm .mp4 .m4v .mov).freeze
#AUDIO_FILE_EXTENSIONS = %w(.ogg .oga .mp3 .wav .flac .opus .aac .m4a .3gp .wma).freeze
# -> not all of them are needed, probably only the ones in IMAGE_STYLES/.. or in a `format: ...` line
#
# Test extension with: ffmpeg -loglevel verbose -f lavfi -i color=red:s=16x16 -frames:v 1 test.png
# Look for "Stream #0:0: Video: png, ..."
OUTPUT_FORMATS = {
    "jpg":  ("-f", "image2", "-c:v", "mjpeg"),
    "jpeg": ("-f", "image2", "-c:v", "mjpeg"),
    "png":  ("-f", "image2", "-c:v", "png"),
    "gif":  ("-f", "image2", "-c:v", "gif"),
    "webp": ("-f", "image2", "-c:v", "webp"),
    "avif": ("-f", "avif", "-c:v", "av1"),
    #"heic": ...,
    #"heif": ...,
    "mp4":  ("-f", "mp4"),
    "webm": ("-f", "vp9"),
    "mp3":  ("-f", "mp3"),
}

def main():
    argv = []
    fds = []
    argv.append(os.path.basename(sys.argv[0]))
    fds.extend([0, 1, 2])
    filenames = ["in*", "out*", "err*"]

    prev = ""
    format = None
    image_format = None
    supported = True
    input_files = []
    output_files = []
    for arg in sys.argv[1:]:
        if prev == "-i" and not arg.startswith("color="):
            input_files.append(arg)
            fd = os.open(arg, os.O_RDONLY)
            remote_fd = FD_BASE + len(fds)
            fds.append(fd)
            filenames.append(arg)
            #arg = f"/dev/fd/{remote_fd}"
            # I found `-fd n fd:`. muxers.texi in ffmpeg sources says `fd: -fd @var{file_descriptor}`.
            # It only works with `-protocol_opts`.
            #argv.insert(-1, "-fd")
            #argv.insert(-1, f"{remote_fd}")
            argv.insert(-1, "-protocol_opts")
            argv.insert(-1, f"fd={remote_fd}")
            arg = "fd:"

        # "-y" says overwrite the output file. The output file is not an argument for that option.
        # Mastodon will add the output file after it, so we use it anyway.
        elif prev == "-y" and arg[0] != "-":
            output_files.append(arg)
            flags = os.O_WRONLY | os.O_CREAT | os.O_TRUNC
            fd = os.open(arg, flags, 0o666)
            remote_fd = FD_BASE + len(fds)
            fds.append(fd)
            filenames.append(arg)
            #arg = f"/dev/fd/{remote_fd}"


            ext = os.path.splitext(arg)[1].lstrip(".")
            if ext in OUTPUT_FORMATS:
                if format == "image2" and OUTPUT_FORMATS[ext][1] == "image2":
                    argv[-1:-1] = OUTPUT_FORMATS[ext][2:]
                else:
                    argv[-1:-1] = OUTPUT_FORMATS[ext]
            elif format is not None and format != "image2":
                pass
            elif format == "image2" and image_format is not None:
                pass
            #elif format is None and ext in VIDEO_FORMATS:
            #    argv.append("-f")
            #    argv.append(VIDEO_FORMATS[ext])
            #elif format == "image2" and ext in IMAGE_FORMATS:
            #    argv.append("-c:v")
            #    argv.append(IMAGE_FORMATS[ext])
            else:
                supported = False

            if True:
                #argv.insert(-1, "-fd")
                #argv.insert(-1, f"{remote_fd}")
                argv.insert(-1, "-protocol_opts")
                argv.insert(-1, f"fd={remote_fd}")
                arg = "fd:"
            else:
                arg = f"pipe:{remote_fd}"

        elif prev == "-loglevel" and arg == "fatal":
            #arg = "error"  # very verbose for some h264 files with errors
            pass

        elif prev == "-f":
            format = arg

        argv.append(arg)
        prev = arg

    #print("DEBUG: %r, %r, %r" % (supported, argv, sys.argv))
    #sys.exit(1)

    if not supported:
        log("DEBUG: ffmpeg call not supported: " + repr(sys.argv))
        if False:
          sys.exit(1)
        else:
            log("ffmpeg: falling back to direct call (insecure)")
            os.execvp(os.path.basename(sys.argv[0]) + "-unwrapped", sys.argv[1:])
            sys.exit(1)  # we should never get here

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
    log(f"ffmpeg: received: {repr(data)}")
    code = int(data)

    for path in output_files:
        log(f"{path}: stat...")
        p = Path(path)
        if p.exists():
            try:
                s = p.stat()
                log(f"{path}: {s.st_size} bytes")
            except OSError as e:
                log(f"{path}: {e}")
        else:
            log(f"{path}: does not exist")

    if code != 0 and True:
        old_umask = os.umask(0o177)
        for path in input_files:
            log(f"{path}: make a copy")
            shutil.copyfile(path, path + ".bak")

    if code != 0 and False:
        log("ffmpeg: falling back to direct call (insecure) because remote call has returned " + repr(code) + ", " + repr(sys.argv))
        os.execvp(os.path.basename(sys.argv[0]) + "-unwrapped", sys.argv[1:])
        sys.exit(1)  # we should never get here
    elif code != 0 and True:
        log("ffmpeg: falling back to direct call (insecure) because remote call has returned " + repr(code) + ", " + repr(sys.argv))
        p = subprocess.run([os.path.basename(sys.argv[0]) + "-unwrapped"] + sys.argv[1:])
        log("ffmpeg: direct call has returned " + repr(p.returncode) + " (remote call had returned " + repr(code) + ")")
        code = p.returncode

    log(f"ffmpeg: returning {code}")
    sys.exit(code)

try:
    main()
except Exception as e:
    print(traceback.format_exc(), file=sys.stderr)
    log("ffmpeg: " + traceback.format_exc())
    sys.exit(1)

