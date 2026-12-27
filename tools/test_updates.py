#!/usr/bin/env python3
"""Plays through everything about versions with the finished app, unseen: a newer one is fetched, saves go
on in the version they were made in or a later one with the same rules, and broken versions do no harm.

    tools/test_updates.py APP PACK [TEST ...]

APP   the app's binary, e.g. Pathforge.app/Contents/MacOS/Pathforge
PACK  a pack to serve as the newer version: build/update.pck

Every test has a home folder and a list of versions of its own; the player's files are never touched.
Works on Mac and Windows. Set JOBS for how many tests run at once and LIMIT for how many seconds a step
may take. For GitHub's machines (tools/test_builds.sh): SEEN=1 for real windows, PICTURES for a folder for
pictures of the screen, WEB=1 for a download from GitHub, and on a Mac DOWNLOADED=1 to open the app as
Finder does. If it has the mark of a downloaded one, macOS then runs it from a folder that it makes up."""
import concurrent.futures
import glob
import hashlib
import http.server
import json
import os
import re
import shutil
import struct
import subprocess
import sys
import tempfile
import threading
import time
import urllib.request

APP, PACK = (os.path.abspath(p) for p in sys.argv[1:3])
SEEN = bool(os.environ.get("SEEN"))
DOWNLOADED = bool(os.environ.get("DOWNLOADED"))
WINDOWS = os.name == "nt"
KIND = "4.7"
NEW = "99.0.0"
LIMIT = float(os.environ.get("LIMIT", "60"))
ROOT = tempfile.mkdtemp(prefix="pathforge-test-")
files = {}  # address -> what the web page answers
slow = {}   # address -> seconds that takes
sent = {}   # address -> how much of it has gone, 0 to 1


class Page(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        body = files.get(self.path)
        if callable(body):
            body = body()
        self.send_response(404 if body is None else 200)
        body = body or b""
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        pieces = 100 if self.path in slow else 1
        for i in range(pieces):
            self.wfile.write(body[len(body) * i // pieces:len(body) * (i + 1) // pieces])
            sent[self.path] = (i + 1) / pieces
            time.sleep(slow.get(self.path, 0) / pieces)

    def log_message(self, *_):
        pass


class Web(http.server.ThreadingHTTPServer):
    def handle_error(self, *_):  # a game that is stopped hangs up
        pass


server = Web(("127.0.0.1", 0), Page)
threading.Thread(target=server.serve_forever, daemon=True).start()
WEB = "http://127.0.0.1:%d" % server.server_address[1]


def read(path):
    with open(path, "rb") as f:
        return f.read()


def photograph(name):
    """A picture of the whole screen, if there is a folder for them."""
    if not os.environ.get("PICTURES"):
        return
    file = os.path.join(os.environ["PICTURES"], name + ".png")
    if WINDOWS:
        subprocess.run(["powershell", "-NoProfile", "-Command", """
            Add-Type -AssemblyName System.Windows.Forms, System.Drawing
            $b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
            $p = New-Object System.Drawing.Bitmap $b.Width, $b.Height
            [System.Drawing.Graphics]::FromImage($p).CopyFromScreen($b.Location, [System.Drawing.Point]::Empty, $b.Size)
            $p.Save('%s')""" % file])
    else:
        subprocess.run(["screencapture", "-x", file])


def in_front():
    """The process that has the keyboard."""
    if WINDOWS:
        import ctypes
        pid = ctypes.c_ulong()
        ctypes.windll.user32.GetWindowThreadProcessId(ctypes.windll.user32.GetForegroundWindow(), ctypes.byref(pid))
        return pid.value
    front = subprocess.run(["lsappinfo", "front"], capture_output=True, text=True).stdout.strip()
    said = subprocess.run(["lsappinfo", "info", "-only", "pid", front], capture_output=True, text=True).stdout
    pid = re.search(r'pid"? *= *(\d+)', said)
    return int(pid.group(1)) if pid else 0


class Home:
    """A player's computer: a home folder, the list on the web page, and the copies of the game that run."""

    def __init__(self, name):
        self.name = name
        self.folder = os.path.join(ROOT, name)
        data = self.folder if WINDOWS else os.path.join(self.folder, "Library", "Application Support")
        self.user = os.path.join(data, "Godot", "app_userdata", "Pathforge")
        self.versions = os.path.join(self.user, "versions", KIND)
        os.makedirs(self.versions)
        self.env = dict(os.environ, HOME=self.folder, APPDATA=self.folder, LOCALAPPDATA=self.folder)
        self.address = "%s/%s/" % (WEB, name)
        self.publish({})

    def publish(self, packs, kind=KIND, checksum=None):
        """Puts packs (version -> bytes) and the list of them on the web page."""
        versions = {}
        for version, pack in packs.items():
            files["/%s/%s.pck" % (self.name, version)] = pack
            versions[version] = {kind: {"url": self.address + version + ".pck", "size": len(pack),
                                        "sha256": checksum or hashlib.sha256(pack).hexdigest()}}
        files["/%s/versions.json" % self.name] = json.dumps(versions).encode()

    def put(self, version, pack):
        with open(os.path.join(self.versions, version + ".pck"), "wb") as f:
            f.write(pack)

    def start(self, *orders):
        up = os.path.join(self.versions, "up")
        if os.path.exists(up):
            os.remove(up)
        command = [APP]
        if DOWNLOADED:
            command = ["open", "-n", "--env", "HOME=" + self.folder, APP.split("/Contents/")[0], "--args"]
        elif not SEEN:
            command.append("--headless")
        return subprocess.Popen(command + ["--", *orders, "updates=" + self.address + "versions.json"],
                                env=self.env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

    def has(self, file):
        return os.path.exists(os.path.join(self.versions, file))

    def up(self):
        """The version that came up last."""
        try:
            return read(os.path.join(self.versions, "up")).decode()
        except OSError:  # not yet, or just being written anew
            return ""

    def wait(self, what, until):
        end = time.time() + LIMIT
        while time.time() < end:
            if until():
                return
            time.sleep(0.05)
        raise AssertionError("%s: not within %d seconds. Files: %s" % (what, LIMIT, sorted(os.listdir(self.versions))))

    def saves(self):
        return sorted(glob.glob(os.path.join(self.user, "saves", "*.save")))

    def made_in(self, version):
        """Says that the save was made in another version."""
        path = self.saves()[0]
        text = read(path).decode()
        assert text.count('"game": "%s"' % OWN) == 1, "the save knows its version"
        with open(path, "wb") as f:
            f.write(text.replace('"game": "%s"' % OWN, '"game": "%s"' % version).encode())

    def running(self):
        """The process ids of this test's copies of the game."""
        if WINDOWS:
            found = subprocess.run(["powershell", "-NoProfile", "-Command",
                                    "Get-CimInstance Win32_Process -Filter \"Name like 'Pathforge%%'\" | "
                                    "Where-Object { $_.CommandLine -like '*%s*' } | ForEach-Object { $_.ProcessId }" % self.address],
                                   capture_output=True, text=True).stdout
        else:
            found = subprocess.run(["pgrep", "-f", "updates=" + self.address], capture_output=True, text=True).stdout
        return [int(pid) for pid in found.split()]

    def gives_way(self, who):
        """The one that goes on has the player's keyboard, too."""
        self.wait(who + " gives way", lambda: len(self.running()) == 1)
        if SEEN:
            self.wait("the keyboard goes along", lambda: in_front() in self.running())

    def stop(self):
        def gone():
            pids = self.running()
            for pid in pids:
                subprocess.run(["taskkill", "/F", "/PID", str(pid)] if WINDOWS else ["kill", "-9", str(pid)], capture_output=True)
            return not pids
        self.wait("stopped", gone)  # again and again: one may just be starting another

    def errors(self):
        out = []
        for log in glob.glob(os.path.join(self.user, "logs", "*.log")):
            with open(log, encoding="utf-8", errors="replace") as f:
                out += [line.strip() for line in f if "SCRIPT ERROR" in line or "Parse Error" in line]
        return out


def spoiled(pack, file):
    """The same pack, with rubbish where one of its files should be."""
    base, directory = struct.unpack("<QQ", pack[24:40])
    at, count = directory + 4, struct.unpack("<I", pack[directory:directory + 4])[0]
    for _ in range(count):
        length, = struct.unpack("<I", pack[at:at + 4])
        name = pack[at + 4:at + 4 + length].rstrip(b"\0").decode()
        offset, size = struct.unpack("<QQ", pack[at + 4 + length:at + 20 + length])
        if name == file or name == file + "c":  # .gd, or .gdc when the scripts are packed as tokens
            return pack[:base + offset] + b"?" * size + pack[base + offset + size:]
        at += 40 + length
    raise ValueError(file + " is not in the pack")


# ------------------------------------------------------------ the tests

def fetches_the_newest(home):
    home.publish({"98.0.0": b"old", NEW: read(PACK)})
    home.start()
    home.wait("fetched", lambda: home.has(NEW + ".pck"))
    home.wait("rehearsed", lambda: home.up() == NEW and len(home.running()) == 1)
    home.stop()
    assert read(os.path.join(home.versions, NEW + ".pck")) == read(PACK), "every byte is right"
    assert not [f for f in os.listdir(home.versions) if f.endswith(".part") or f == "starting"], os.listdir(home.versions)
    home.start()
    home.wait("the new one", lambda: home.up() == NEW)


def shows_how_far_it_has_come(home):
    address = "/%s/%s.pck" % (home.name, NEW)
    home.publish({NEW: read(PACK)})
    slow[address] = 12
    home.start()
    home.wait("half of it", lambda: sent.get(address, 0) > 0.5)
    photograph("fetching")
    home.wait("fetched", lambda: home.up() == NEW and len(home.running()) == 1)
    time.sleep(1.0)
    photograph("ready")


def does_not_take_a_wrong_checksum(home):
    home.publish({NEW: b"not what was promised"}, checksum="0" * 64)
    asked = []
    files["/%s/%s.pck" % (home.name, NEW)] = lambda: asked.append(1) or b"not what was promised"
    home.start()
    home.wait("three tries", lambda: len(asked) >= 3)
    time.sleep(1.0)
    assert not home.has(NEW + ".pck") and home.running(), "it is not kept, and the game goes on"


def needs_no_connection(home):
    files.pop("/%s/versions.json" % home.name)
    home.start()
    home.wait("up", home.up)
    time.sleep(1.0)
    assert home.running(), "the game goes on"


def leaves_other_shells_alone(home):
    home.publish({NEW: read(PACK)}, kind="99.9")
    home.start()
    home.wait("up", home.up)
    time.sleep(2.0)
    assert not home.has(NEW + ".pck"), "a pack for another kind of shell is not fetched"


def a_new_game_starts_in_the_newest(home):
    home.put(NEW, read(PACK))
    home.start("version=" + OWN, "--maze", "--then=restart")
    if SEEN and os.environ.get("PICTURES"):  # the bar goes on from one copy to the other
        home.wait("the next one is started", lambda: len(home.running()) == 2)
        for i in range(8):
            photograph("loading-%d" % i)
            time.sleep(0.2)
    home.wait("the new one", lambda: home.up() == NEW)
    home.gives_way("the old one")


def the_title_is_that_of_the_newest(home):
    home.put(NEW, read(PACK))
    home.start("version=" + OWN, "--maze", "--then=title")
    home.wait("the new one", lambda: home.up() == NEW)
    home.gives_way("the old one")


def a_save_goes_on_in_its_version(home):
    home.start("--maze", "--then=save")
    home.wait("saved", home.saves)
    time.sleep(0.5)
    home.stop()
    home.made_in(OWN)
    home.put(NEW, read(PACK))
    home.start("--maze", "--then=load")
    home.wait("the newest first", lambda: home.up() == NEW)
    home.wait("then the save's own", lambda: home.up() == OWN)
    home.gives_way("the new one")
    time.sleep(8.0 if SEEN else 1.0)
    photograph("save")
    home.stop()
    # And it is that game which goes on, not a new one: saved again it is the same.
    home.start("version=" + OWN, "load=user://saves/" + os.path.basename(home.saves()[0]), "--then=save")
    home.wait("saved again", lambda: len(home.saves()) == 2)
    time.sleep(0.5)
    first, second = (read(path).decode() for path in home.saves())
    for what in ["map_seed", "belts_built", "next_id", "lives", "tick"]:
        values = [re.search(r'"%s": (\S+)' % what, text).group(1) for text in (first, second)]
        if what in ["tick", "next_id"]:  # it goes on at once (until 0.8.6 it waited, paused, for the player)
            came = [float(value.strip(",")) for value in values]
            assert came[0] <= came[1] < came[0] + 600, (what, values)
        else:
            assert values[0] == values[1], (what, values)


def an_old_version_is_fetched_for_its_save(home):
    home.start("--maze", "--then=save")
    home.wait("saved", home.saves)
    time.sleep(0.5)
    home.stop()
    home.made_in(OLD)
    home.publish({OLD: read(PACK)})
    first = home.start("--maze", "--then=load")
    home.wait("the old version is fetched", lambda: home.has(OLD + ".pck"))
    home.wait("and takes over", lambda: first.poll() is not None and home.up() == OLD and len(home.running()) == 1)


def a_save_gets_the_fixes(home):
    home.put("98.1.0", read(PACK))
    home.start("version=98.1.0", "--maze", "--then=save")
    home.wait("saved", home.saves)
    time.sleep(0.5)
    home.stop()
    # A newer one with the same rules has come: the save goes on in it, at once.
    home.put("98.1.1", read(PACK))
    first = home.start("--maze", "--then=load")
    home.wait("the newest", lambda: home.up() == "98.1.1")
    time.sleep(4.0)
    assert first.poll() is None and home.up() == "98.1.1", "no other version was needed: " + home.up()
    home.stop()
    # Then one with new rules, and the last fixes for the old ones are still to be fetched.
    home.put(NEW, read(PACK))
    home.publish({"98.1.2": read(PACK), NEW: read(PACK)})
    first = home.start("--maze", "--then=load")
    home.wait("the last fixes are fetched", lambda: home.has("98.1.2.pck"))
    home.wait("and take over", lambda: first.poll() is not None and home.up() == "98.1.2" and len(home.running()) == 1)


def an_old_title_gives_way(home):
    home.put(OLD, read(PACK))
    home.start("version=" + OLD)
    home.wait("the old one", lambda: home.up() == OLD)
    home.wait("then the newest", lambda: home.up() == OWN)


def a_broken_version_is_put_aside(home):
    home.put(NEW, spoiled(read(PACK), "game/title.gd"))
    home.publish({NEW: read(PACK)})
    home.start()
    home.wait("put aside", lambda: home.has(NEW + ".bad"))
    home.wait("the shell's own", lambda: home.up() == OWN)
    time.sleep(1.5)
    assert not home.has(NEW + ".pck"), "it is not fetched again"


def a_broken_version_is_never_used(home):
    home.publish({NEW: spoiled(read(PACK), "game/title.gd")})
    home.start()
    home.wait("rehearsed in vain", lambda: home.has(NEW + ".bad"))
    assert not home.has(NEW + ".pck") and len(home.running()) == 1, "the game goes on as if nothing had happened"
    home.stop()
    home.start()
    home.wait("the shell's own", lambda: home.up() == OWN)
    time.sleep(1.5)
    assert not home.has(NEW + ".pck"), "it is not fetched again"


def rubbish_is_put_aside(home):
    home.put(NEW, b"this is no pack at all")
    home.start()
    home.wait("put aside", lambda: home.has(NEW + ".bad"))
    home.wait("the shell's own", lambda: home.up() == OWN)


def rubbish_that_is_asked_for_is_put_aside(home):
    home.put(NEW, b"this is no pack at all")
    home.start("version=" + NEW, "load=user://saves/none.save")
    home.wait("the shell's own", lambda: home.up() == OWN)
    assert home.has(NEW + ".bad")


def a_new_game_starts_even_if_the_newest_is_broken(home):
    home.put(NEW, spoiled(read(PACK), "game/main.gd"))
    first = home.start("version=" + OWN, "--maze", "--then=restart")
    home.wait("tried, again and again, and put aside", lambda: home.has(NEW + ".bad"))
    home.wait("only the first one is left", lambda: len(home.running()) == 1)
    time.sleep(2.0)
    assert first.poll() is None and home.running() == [first.pid], "the first one goes on"


def tidies_up(home):
    home.put("97.0.0", read(PACK))
    home.put("98.0.0", read(PACK))
    home.put(NEW, read(PACK))
    os.makedirs(os.path.join(home.user, "saves"))
    home.start("version=" + OWN, "--maze", "--then=save")
    home.wait("saved", home.saves)
    time.sleep(0.5)
    home.stop()
    home.made_in("98.0.0")
    home.start()
    home.wait("the newest", lambda: home.up() == NEW)
    home.wait("what nothing needs is gone", lambda: not home.has("97.0.0.pck"))
    assert home.has("98.0.0.pck") and home.has(NEW + ".pck"), "what a save needs stays"


def comes_from_github(home):
    """Any large file of a release will do: whether it is a game, nobody knows before it has come."""
    key = {"Authorization": "Bearer " + os.environ["GH_TOKEN"]} if os.environ.get("GH_TOKEN") else {}
    with urllib.request.urlopen(urllib.request.Request(
            "https://api.github.com/repos/sirfncy/pathforge/releases/tags/v0.3.0", headers=key)) as answer:
        file = next(a for a in json.load(answer)["assets"] if a["name"] == "Pathforge-windows.zip")
    checksum = file["digest"].split(":")[1]
    files["/%s/versions.json" % home.name] = json.dumps({NEW: {KIND: {
        "url": file["browser_download_url"], "size": file["size"], "sha256": checksum}}}).encode()
    home.start()
    home.wait("fetched, and found to be no game", lambda: home.has(NEW + ".bad"))
    assert hashlib.sha256(read(os.path.join(home.versions, NEW + ".bad"))).hexdigest() == checksum


def play(test):
    home = Home(test.__name__)
    clock = time.time()
    try:
        test(home)
        wrong = home.errors() if "broken" not in test.__name__ else []
        return test.__name__, "; ".join(wrong[:3]), time.time() - clock
    except Exception as e:  # noqa: BLE001 - whatever it is, it is a failed test
        photograph("failed_" + test.__name__)
        return test.__name__, "%s %s %s" % (type(e).__name__, e, home.errors()[:3]), time.time() - clock
    finally:
        home.stop()


# The shell's own version: the one that comes up in an empty home.
first_home = Home("first")
first_home.start()
try:
    first_home.wait("the app comes up", first_home.up)
except AssertionError:
    photograph("failed")
    raise
OWN = first_home.up()
if DOWNLOADED:
    place = subprocess.run(["ps", "-o", "comm=", "-p", str(first_home.running()[0])], capture_output=True, text=True).stdout.strip()
    print("It runs from", place)
    assert "/AppTranslocation/" in place
first_home.stop()
OLD = "0.0.1"
print("The app holds version", OWN)

tests = [fetches_the_newest, shows_how_far_it_has_come, does_not_take_a_wrong_checksum, needs_no_connection, leaves_other_shells_alone,
         a_new_game_starts_in_the_newest, the_title_is_that_of_the_newest, a_save_goes_on_in_its_version,
         an_old_version_is_fetched_for_its_save, a_save_gets_the_fixes, an_old_title_gives_way, a_broken_version_is_put_aside,
         a_broken_version_is_never_used, rubbish_is_put_aside, rubbish_that_is_asked_for_is_put_aside,
         a_new_game_starts_even_if_the_newest_is_broken, tidies_up]
if os.environ.get("WEB"):
    tests.append(comes_from_github)
if len(sys.argv) > 3:
    tests = [test for test in tests if test.__name__ in sys.argv[3:]]
failed = 0
with concurrent.futures.ThreadPoolExecutor(int(os.environ.get("JOBS", "4"))) as pool:
    for name, wrong, seconds in pool.map(play, tests):
        failed += bool(wrong)
        print("%-6s %-48s %5.1f s  %s" % ("FAILED" if wrong else "ok", name.replace("_", " "), seconds, wrong))
if not failed:
    shutil.rmtree(ROOT, ignore_errors=True)
else:
    print("Their homes are left in", ROOT)
print("%d OF %d FAILED" % (failed, len(tests)) if failed else "ALL %d TESTS OK" % len(tests))
sys.exit(1 if failed else 0)
