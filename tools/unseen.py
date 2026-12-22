#!/usr/bin/env python3
"""Runs Godot with all its graphics but unseen and unheard: no window, no icon in the Dock, no sound,
and the keyboard stays where it is. For pictures and tests on a Mac:

    tools/unseen.py --path . --resolution 1600x900 --script tools/logo.gd -- ...

Godot draws this way when it runs inside the editor. It then wants an editor to talk to, so this
listens to it and throws away what it says."""
import os
import socket
import subprocess
import sys
import threading

GODOT = os.environ.get("GODOT", os.path.expanduser("~/Downloads/Godot.app/Contents/MacOS/Godot"))
LIMIT = float(os.environ.get("LIMIT", "900"))  # seconds; then something is stuck, and it is stopped


def listen(server):
    while True:
        talk, _ = server.accept()
        threading.Thread(target=swallow, args=(talk,), daemon=True).start()


def swallow(talk):
    try:
        while talk.recv(65536):
            pass
    except OSError:
        pass


server = socket.create_server(("127.0.0.1", 0))
threading.Thread(target=listen, args=(server,), daemon=True).start()
game = subprocess.Popen([GODOT, "--embedded", "--remote-debug", "tcp://127.0.0.1:%d" % server.getsockname()[1],
                         "--ignore-error-breaks", "--audio-driver", "Dummy", *sys.argv[1:]])
try:
    sys.exit(game.wait(LIMIT))
except subprocess.TimeoutExpired:
    game.kill()
    sys.exit("stopped after %d seconds" % LIMIT)
except KeyboardInterrupt:
    game.terminate()
