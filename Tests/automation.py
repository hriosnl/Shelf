"""Run shelfctl against the disposable AppKit host with its own command directory."""

import json
import os
from pathlib import Path
import subprocess
import sys
import time

work = Path(sys.argv[1])
commands = work / "commands"
if not __debug__ or Path(os.environ["SHELF_AUTOMATION_DIR"]) != commands:
    sys.exit("Automation checks require assertions and an isolated command directory")
commands.mkdir()
cli = work / "shelfctl"


def send(*args):
    return subprocess.check_output([cli, *args], text=True, timeout=8)


def status():
    return json.loads(send("status"))


# A previous result must never satisfy a command, even when Shelf is unavailable.
(commands / "status.json").write_text('{"itemCount":42}')
stale = subprocess.run([cli, "status"], capture_output=True, text=True, timeout=8)
assert stale.returncode != 0 and not stale.stdout and "Timed out" in stale.stderr
assert not list(commands.glob("*.request"))
print("PASS: stale status and missing app produce a timeout")

a, b, c = [work / name for name in ("first.txt", "second.txt", "third.txt")]
for path in (a, b, c):
    path.write_text(path.name)

# Both clients must still be waiting when the app starts.
clients = [subprocess.Popen([cli, "add", path]) for path in (a, b)]
deadline = time.monotonic() + 3
while len(list(commands.glob("*.request"))) < 2:
    assert time.monotonic() < deadline, "missing concurrent request"
    time.sleep(0.01)
assert all(client.poll() is None for client in clients)

app = subprocess.Popen([work / "ShelfTests", work, "--bridge"])
try:
    for client in clients:
        assert client.wait(timeout=6) == 0
    assert {item["name"] for item in status()["items"]} == {a.name, b.name}
    print("PASS: overlapping commands survive delayed startup")

    send("hide")
    assert not status()["panelVisible"]
    send("show")
    assert status()["panelVisible"]
    send("toggle")
    assert not status()["panelVisible"]
    print("PASS: hide, show and toggle")

    send("clear")
    assert status()["itemCount"] == 0
    send("add", c)
    send("clear")
    send("add", a, a, b, c)
    assert [item["name"] for item in status()["items"]] == [a.name, b.name, c.name]
    send("remove", b)
    assert [item["name"] for item in status()["items"]] == [a.name, c.name]
    print("PASS: ordered clear, add, deduplication and removal")

    for mode in ("copy", "move"):
        send("setMode", mode)
        assert status()["transferMode"] == mode
    send("clear")
    assert status()["itemCount"] == 0
    assert all(path.read_text() == path.name for path in (a, b, c))
    assert not list(commands.glob("*.request")) and not list(commands.glob("*.reply"))
    print("PASS: mode changes, final Clear and command cleanup")
finally:
    app.terminate()
    app.wait(timeout=5)
