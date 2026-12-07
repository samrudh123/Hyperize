#!/usr/bin/python3
"""Who is holding the screen awake over D-Bus (org.freedesktop.ScreenSaver).

    idle-inhibits.py      watch: prints one JSON line per change,
                          {"n": 1, "who": ["xdg-desktop-portal-gtk: Playing video"]}

Browsers don't use Wayland's idle-inhibit protocol here: Zen/Firefox asks the
xdg-desktop-portal (Inhibit, flag idle) and the GTK portal backend turns that
into org.freedesktop.ScreenSaver.Inhibit — owned by hypridle. So hypridle
won't dim/lock, but Hyprland never hears of it (no `inhibitingIdle` on the
window) and Quickshell's IdleMonitor still goes idle. SeasonState runs this so
a playing video keeps the winter snow-in away.

It watches the bus (busctl monitor — allowed for the same user): Inhibit
calls, hypridle's replies (the cookie) and UnInhibit; a caller that leaves the
bus drops its cookies (as hypridle does). Inhibits taken before it started are
unknown (counted from 0). Exits when the ScreenSaver name changes owner
(hypridle restarted) — the caller restarts it.
"""
import json
import subprocess
import sys

SS = "org.freedesktop.ScreenSaver"


def owner():
    try:
        out = subprocess.run(["busctl", "--user", "status", SS],
                             capture_output=True, text=True, timeout=5).stdout
    except (OSError, subprocess.TimeoutExpired):
        return None
    for line in out.splitlines():
        if line.startswith("UniqueName="):
            return line.split("=", 1)[1]
    return None


def main():
    ss = owner()
    held = {}       # cookie → (caller, "app: reason")
    pending = {}    # (caller, call serial) → "app: reason"
    last = None

    def report():
        nonlocal last
        who = sorted(v[1] for v in held.values())
        line = json.dumps({"n": len(who), "who": who})
        if line != last:
            last = line
            print(line, flush=True)

    report()
    if not ss:
        sys.exit(1)
    matches = [
        f"type='method_call',interface='{SS}'",
        f"type='method_return',sender='{ss}'",
        "type='signal',sender='org.freedesktop.DBus',member='NameOwnerChanged'",
    ]
    cmd = ["busctl", "--user", "monitor", "--json=short"]
    for m in matches:
        cmd += ["--match", m]
    p = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True)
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
                held.pop(data[0], None)
                report()
        elif kind == "method_return" and msg.get("sender") == ss:
            key = (msg.get("destination"), msg.get("reply_cookie"))
            if key in pending and data:
                held[data[0]] = (key[0], pending.pop(key))
                report()
        elif kind == "signal" and len(data) >= 3:
            name, old, new = data[0], data[1], data[2]
            if name == SS and new != ss:
                break                                   # hypridle restarted
            if name.startswith(":") and not new:        # a caller left the bus
                for c in [c for c, v in held.items() if v[0] == name]:
                    del held[c]
                for k in [k for k in pending if k[0] == name]:
                    del pending[k]
                report()
    p.terminate()
    print(json.dumps({"n": 0, "who": []}), flush=True)


if __name__ == "__main__":
    try:
        main()
    except (KeyboardInterrupt, BrokenPipeError):
        pass
