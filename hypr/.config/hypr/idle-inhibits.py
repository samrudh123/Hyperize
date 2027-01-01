#!/usr/bin/python3
"""Who is holding the screen awake over D-Bus (org.freedesktop.ScreenSaver).

    idle-inhibits.py      runs for the whole session (a second one exits) and
                          keeps $XDG_RUNTIME_DIR/idle-inhibits.json up to date:
                          {"n": 1, "who": ["zen: Playing video"], "held": [...]}

Browsers don't use Wayland's idle-inhibit protocol here: Zen/Firefox asks
org.freedesktop.ScreenSaver (owned by hypridle), directly or through the
xdg-desktop-portal — for a muted video too, not for one without an audio
track. So hypridle won't dim/lock, but Hyprland never hears of it (no
`inhibitingIdle` on the window) and Quickshell's IdleMonitor still goes idle.
SeasonState reads the file so a playing video keeps the winter snow-in and the
New Year fireworks away.

The bus can't be asked who holds one, only watched (busctl monitor — allowed
for the same user): Inhibit calls, hypridle's replies (the cookie) and
UnInhibit; a caller that leaves the bus drops its cookies. An app asks ONCE
per video, so this must already run when it starts: SeasonState starts it with
the shell, and it outlives shell reloads. The held ones survive a restart of
this script (read back from the file) and of hypridle (the video still plays).
"""
import fcntl
import json
import os
import signal
import subprocess
import sys
import time

SS = "org.freedesktop.ScreenSaver"
RUN = os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}"
FILE = os.path.join(RUN, "idle-inhibits.json")

held = {}       # (caller, cookie) → "app: reason"
last = None


def report():
    global last
    line = json.dumps({"n": len(held), "who": sorted(held.values()),
                       "held": [[c, k, w] for (c, k), w in held.items()]})
    if line == last:
        return
    last = line
    with open(FILE + ".tmp", "w") as f:
        f.write(line + "\n")
    os.replace(FILE + ".tmp", FILE)


def busctl(*args):
    try:
        r = subprocess.run(["busctl", "--user", *args], capture_output=True, text=True, timeout=5)
    except (OSError, subprocess.TimeoutExpired):
        return None
    return r.stdout if r.returncode == 0 else None


def owner():
    for line in (busctl("status", SS) or "").splitlines():
        if line.startswith("UniqueName="):
            return line.split("=", 1)[1]
    return None


def prune():
    """Forget callers that left the bus while nobody watched."""
    out = busctl("list", "--unique", "--no-legend")
    if out is None:
        return
    names = {line.split()[0] for line in out.splitlines() if line.strip()}
    for k in [k for k in held if k[0] not in names]:
        del held[k]


def watch(ss):
    """Until the ScreenSaver name changes owner (hypridle restarted)."""
    pending = {}    # (caller, call serial) → "app: reason"
    cmd = ["busctl", "--user", "monitor", "--json=short"]
    for m in (f"type='method_call',interface='{SS}'",
              f"type='method_return',sender='{ss}'",
              "type='signal',sender='org.freedesktop.DBus',member='NameOwnerChanged'"):
        cmd += ["--match", m]
    p = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True)
    try:
        prune()
        report()
        for raw in p.stdout:
            try:
                msg = json.loads(raw)
            except ValueError:
                continue
            kind = msg.get("type")
            data = (msg.get("payload") or {}).get("data") or []
            if kind == "method_call" and msg.get("interface") == SS:
                if msg.get("member") == "Inhibit" and len(data) >= 2:
                    pending[(msg.get("sender"), msg.get("cookie"))] = f"{data[0]}: {data[1]}"
                elif msg.get("member") == "UnInhibit" and data:
                    held.pop((msg.get("sender"), data[0]), None)
            elif kind == "method_return" and msg.get("sender") == ss:
                key = (msg.get("destination"), msg.get("reply_cookie"))
                if key in pending and data:
                    held[(key[0], data[0])] = pending.pop(key)
            elif kind == "signal" and len(data) >= 3:
                name, new = data[0], data[2]
                if name == SS and new != ss:
                    return
                if name.startswith(":") and not new:    # a caller left the bus
                    for d in (held, pending):
                        for k in [k for k in d if k[0] == name]:
                            del d[k]
            report()
    finally:
        p.terminate()


def main():
    lock = open(os.path.join(RUN, "idle-inhibits.lock"), "w")
    try:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError:
        return                                          # one runs already
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
    try:
        with open(FILE) as f:
            held.update({(c, k): w for c, k, w in json.load(f)["held"]})
    except (OSError, ValueError, KeyError, TypeError):
        pass
    prune()
    report()
    while os.path.exists(os.path.join(RUN, "bus")):     # the session's bus
        ss = owner()
        if ss:
            watch(ss)
            time.sleep(0.2)
        else:
            time.sleep(3)


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        pass
