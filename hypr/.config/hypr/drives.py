#!/usr/bin/python3
"""Drives — pendrives, SD cards, USB disks and disk images, for the bottom
bar's drives pill (Drives.qml / DrivesPill.qml / DrivesPopup.qml).

    drives.py watch            one JSON line per change; ALSO the automounter
    drives.py eject DRIVE      safe removal: unmount every volume on it (which
                               flushes what is still in RAM), lock encrypted
                               ones, then power the drive off (or detach a
                               disk image). Prints {"ok", "msg"}.
    drives.py unmount DEV      unmount one volume, leave it plugged in
    drives.py mount DEV        mount one volume (after an unmount)
    drives.py unlock DEV       unlock an encrypted volume (prompts in a terminal)
    drives.py open PATH        open a folder in yazi

Everything goes through udisks2 over D-Bus — what GNOME Files uses — so no
root: polkit lets the person at the seat mount, unmount and power off
removable drives. The UDisks.Client signals every change (plug, unplug,
mount, unmount), so `watch` is event-driven; free space is re-read every
5 s, and only while something is mounted.

WHY THIS EXISTS: on GNOME the shell mounts a pendrive when you plug it in.
Hyprland has nothing doing that, so a stick just sat there unmounted and
invisible. `watch` mounts each new removable volume ONCE (unmount it and it
stays unmounted until replugged); the internal disk (HintSystem) is never
touched — mount-windows.sh owns the Windows partition.

Notifications: "mounted" (click = open in yazi), "safe to remove", "busy"
(with the apps holding it) and "removed without ejecting".
"""

import json
import os
import subprocess
import sys

import gi
gi.require_version("UDisks", "2.0")
from gi.repository import GLib, UDisks  # noqa: E402

SELF = os.path.abspath(__file__)
HOME = os.path.expanduser("~")
YAZI = os.path.join(HOME, ".config/yazi/yazi-live.sh")
UID = os.getuid()
NO_ASK = GLib.Variant("a{sv}", {"auth.no_user_interaction": GLib.Variant("b", True)})
DEBUG = os.environ.get("DRIVES_DEBUG") == "1"


def log(*a):
    if DEBUG:
        print("[drives]", *a, file=sys.stderr, flush=True)


NOTE_IDS = os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), "drives-notify.json")


def notify(title, body="", icon="drive-removable-media", urgency="normal", open_path=None,
           key=None, timeout=None):
    """key: notifications with the same key replace each other (the "in use"
    warning turns into "safe to remove" instead of both piling up)."""
    if os.environ.get("DRIVES_QUIET") == "1":            # tests
        log("notify:", title, "|", body)
        return
    args = ["notify-send", "-a", "Drives", "-i", icon, "-u", urgency]
    if timeout:
        args += ["-t", str(timeout)]
    if open_path:
        # click (mako click.sh → default action) opens it in yazi; notify-send
        # -A waits for the click, so it runs detached in its own shell
        sh = 'a=$(notify-send -A "default=Open" -A "open=Open in yazi" "$@"); ' \
             'case "$a" in default|open) exec /usr/bin/python3 "$DRIVES_SELF" open "$DRIVES_PATH";; esac'
        subprocess.Popen(["sh", "-c", sh, "sh"] + args[1:] + [title, body], start_new_session=True,
                         env=dict(os.environ, DRIVES_SELF=SELF, DRIVES_PATH=open_path),
                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        return
    ids = {}
    if key:
        try:
            with open(NOTE_IDS) as f:
                ids = json.load(f)
        except (OSError, ValueError):
            pass
        if ids.get(key):
            args += ["-r", str(ids[key])]
        args.append("-p")
    # waited for: the actions run as Quickshell children, and a detached
    # notify-send could be killed with them before it got through
    try:
        out = subprocess.run(args + [title, body], capture_output=True, text=True, timeout=5).stdout.strip()
    except (OSError, subprocess.SubprocessError):
        return
    if key and out.isdigit():
        ids[key] = int(out)
        try:
            with open(NOTE_IDS, "w") as f:
                json.dump(ids, f)
        except OSError:
            pass


def human(n):
    n = float(n or 0)
    for unit in ("B", "KB", "MB", "GB", "TB"):
        if n < 1000 or unit == "TB":
            return (f"{n:.0f} {unit}" if n >= 100 or unit == "B" else f"{n:.1f} {unit}")
        n /= 1000


# ── reading udisks ──────────────────────────────────────────────────────────

class Model:
    def __init__(self):
        self.client = UDisks.Client.new_sync(None)

    def objects(self):
        return self.client.get_object_manager().get_objects()

    def obj(self, path):
        return self.client.get_object(path) if path and path != "/" else None

    def owner(self, o):
        """The object path a volume belongs to for the pill (its drive, or a
        disk image's own loop device), and whether it counts at all."""
        b = o.get_block()
        if b is None:
            return None
        drive_path = b.props.drive
        if drive_path == "/" and b.props.crypto_backing_device != "/":
            backing = self.obj(b.props.crypto_backing_device)
            if backing is None or backing.get_block() is None:
                return None
            if backing.get_block().props.hint_system:
                return None
            return self.owner(backing)
        if drive_path == "/":
            # disk images (.iso, .img) the user attached: the loop device is the "drive"
            loop = o.get_loop()
            if loop is None and o.get_partition() is not None:
                parent = self.obj(o.get_partition().props.table)
                loop = parent.get_loop() if parent else None
                if loop is not None:
                    return parent.get_object_path()
            if loop is not None and loop.props.setup_by_uid == UID:
                return o.get_object_path()
            return None
        if b.props.hint_system or b.props.hint_ignore:
            return None
        return drive_path

    def volumes(self):
        """{owner path: [volume objects]} for every removable volume."""
        out = {}
        for o in self.objects():
            b = o.get_block()
            if b is None or b.props.hint_ignore:
                continue
            if o.get_filesystem() is None and o.get_encrypted() is None:
                continue          # partition tables, swap, extended partitions …
            own = self.owner(o)
            if own:
                out.setdefault(own, []).append(o)
        return out

    def cleartext_of(self, o):
        path = o.get_object_path()
        for x in self.objects():
            b = x.get_block()
            if b is not None and b.props.crypto_backing_device == path:
                return x
        return None


def vol_info(m, o):
    b = o.get_block()
    fs = o.get_filesystem()
    mounts = list(fs.props.mount_points) if fs else []
    v = {
        "dev": b.props.preferred_device or b.props.device,
        "obj": o.get_object_path(),
        "label": b.props.id_label or "",
        "fs": b.props.id_type or "",
        "size": b.props.size,
        "mount": mounts[0] if mounts else "",
        "ro": bool(b.props.read_only),
        "encrypted": o.get_encrypted() is not None,
        "locked": False,
        "used": 0,
        "total": 0,
    }
    if v["encrypted"]:
        v["locked"] = m.cleartext_of(o) is None
    if v["mount"]:
        try:
            st = os.statvfs(v["mount"])
            v["total"] = st.f_blocks * st.f_frsize
            v["used"] = (st.f_blocks - st.f_bfree) * st.f_frsize
        except OSError:
            pass
    return v


def drive_info(m, path, vols):
    o = m.obj(path)
    d = o.get_drive() if o else None
    vinfo = [vol_info(m, v) for v in vols]
    # an unlocked container is shown by its cleartext volume
    vinfo = [v for v in vinfo if not (v["encrypted"] and not v["locked"])]
    vinfo.sort(key=lambda v: v["dev"])
    if d is not None:
        bus = d.props.connection_bus or ""
        kind = ("optical" if d.props.optical else
                "sd" if bus == "sdio" or "sd" in (d.props.media or "") or "flash_sd" in (d.props.media_compatibility or []) else
                "usb" if bus == "usb" else "disk")
        name = " ".join(x for x in (d.props.vendor.strip(), d.props.model.strip()) if x) or "Drive"
        size = d.props.size
        power = bool(d.props.can_power_off)
        eject = bool(d.props.ejectable)
    else:
        kind, power, eject = "image", False, False
        loop = o.get_loop() if o else None
        f = str(loop.props.backing_file or "").rstrip("\0") if loop else ""
        name = os.path.basename(f) or "Disk image"
        size = o.get_block().props.size if o else 0
    label = next((v["label"] for v in vinfo if v["label"]), "") or name
    return {"id": path, "name": name, "label": label, "kind": kind, "size": size,
            "canPowerOff": power, "ejectable": eject, "vols": vinfo}


def state(m):
    drives = [drive_info(m, p, vols) for p, vols in m.volumes().items()]
    drives = [d for d in drives if d["vols"]]
    drives.sort(key=lambda d: d["id"])
    return {"drives": drives}


# ── watch: the pill's feed + the automounter ────────────────────────────────

def cmd_watch():
    # SIGTERM us when Quickshell exits (an idle watcher never hits a broken pipe)
    import ctypes
    import signal
    ctypes.CDLL("libc.so.6", use_errno=True).prctl(1, signal.SIGTERM)   # PR_SET_PDEATHSIG

    m = Model()
    loop = GLib.MainLoop()
    st = {"last": None, "src": 0, "tried": set(), "mounted": {}}

    def automount():
        vols = m.volumes()
        alive = {o.get_object_path() for vs in vols.values() for o in vs}
        st["tried"] &= alive                      # replugged → automount again
        for vs in vols.values():
            for o in vs:
                path = o.get_object_path()
                fs = o.get_filesystem()
                if fs is None or path in st["tried"]:
                    continue
                if list(fs.props.mount_points):
                    st["tried"].add(path)             # already mounted (by Files, at boot …)
                    continue
                b = o.get_block()
                image = (m.owner(o) or "").startswith("/org/freedesktop/UDisks2/block_devices/")
                # NOT marked as tried yet: right after plug-in udisks shows the
                # filesystem before it has worked out the hints (HintAuto is
                # still false for a moment) — the next change brings it back
                if not b.props.hint_auto and not image:
                    log("not auto (yet):", b.props.device)
                    continue
                st["tried"].add(path)
                label = b.props.id_label or os.path.basename(b.props.device)
                log("mounting", b.props.device)

                def done(fs_, res, label=label):
                    try:
                        mp = fs_.call_mount_finish(res)
                    except GLib.Error as e:
                        if "AlreadyMounted" not in e.message:
                            notify(f"Couldn't mount {label}", e.message.split(": ", 1)[-1],
                                   icon="dialog-warning", timeout=10000)
                        return
                    try:
                        s = os.statvfs(mp)
                        free = human(s.f_bavail * s.f_frsize) + " free of " + human(s.f_blocks * s.f_frsize)
                    except OSError:
                        free = ""
                    notify(f"{label} is ready", free + ("  ·  " if free else "") + "click to open",
                           open_path=mp)
                fs.call_mount(NO_ASK, None, done)

    def emit():
        st["src"] = 0
        automount()
        s = state(m)
        st["mounted"] = {v["obj"]: (v["label"] or d["label"]) for d in s["drives"] for v in d["vols"] if v["mount"]}
        line = json.dumps(s, ensure_ascii=False)
        if line != st["last"]:
            st["last"] = line
            print(line, flush=True)
        return False

    def soon(*_):
        if not st["src"]:
            st["src"] = GLib.timeout_add(250, emit)

    def removed(_mgr, o):
        # Pulled out while still mounted: the object goes away with its last
        # MountPoints still set (a proper eject — ours, Files', udisksctl —
        # unmounts first, and udisks only returns from Unmount once the mount
        # points have cleared, so those never land here).
        path = o.get_object_path()
        fs = o.get_filesystem()
        if path in st["mounted"] and fs is not None and list(fs.props.mount_points):
            notify(f"{st['mounted'][path]} was removed without ejecting",
                   "Files copied in the last moments may be missing or damaged. Eject it first next time.",
                   icon="dialog-warning", urgency="critical")
        soon()

    m.client.connect("changed", soon)
    m.client.get_object_manager().connect("object-removed", removed)
    # free space while something is mounted
    GLib.timeout_add_seconds(5, lambda: (st["mounted"] and soon(), True)[1])
    emit()
    try:
        loop.run()
    except KeyboardInterrupt:
        pass


# ── actions ─────────────────────────────────────────────────────────────────

def holders(mounts):
    """Names of the processes keeping these mount points busy (cwd, open
    files, mapped libraries) — the answer to "target is busy"."""
    def inside(p):
        return any(p == mp or p.startswith(mp + "/") for mp in mounts)
    found = {}
    for pid in filter(str.isdigit, os.listdir("/proc")):
        if int(pid) == os.getpid():
            continue
        base = f"/proc/{pid}"
        hit = False
        try:
            for link in ("cwd", "root", "exe"):
                try:
                    if inside(os.readlink(f"{base}/{link}")):
                        hit = True
                        break
                except OSError:
                    pass
            if not hit:
                for fd in os.listdir(f"{base}/fd"):
                    try:
                        if inside(os.readlink(f"{base}/fd/{fd}")):
                            hit = True
                            break
                    except OSError:
                        pass
            if hit:
                with open(f"{base}/comm") as f:
                    name = f.read().strip()
                found.setdefault(name, []).append(int(pid))
        except OSError:
            continue
    return found


def fail(msg, title=None, body=None, key=None):
    if title:
        notify(title, body or msg, icon="dialog-warning", key=key, timeout=10000)
    print(json.dumps({"ok": False, "msg": msg}), flush=True)
    sys.exit(1)


def unmount_obj(m, o, label):
    fs = o.get_filesystem()
    if fs is None:
        return
    mounts = list(fs.props.mount_points)
    if not mounts:
        return
    try:
        fs.call_unmount_sync(NO_ASK, None)
    except GLib.Error as e:
        if "DeviceBusy" in e.message or "target is busy" in e.message:
            who = holders(mounts)
            names = ", ".join(f"{n} ({', '.join(map(str, p))})" for n, p in sorted(who.items()))
            msg = ("in use by " + names) if names else "in use by another program"
            fail(msg, f"Can't eject {label} yet — it's in use",
                 (("Close or move out of it: " + names) if names else
                  "Something still has files open on it.") + "\nNothing was lost; try again after.",
                 key=label)
        if "NotMounted" in e.message:
            return
        fail(e.message.split(": ", 1)[-1], f"Couldn't unmount {label}")


def find_drive(m, drive_id):
    vols = m.volumes()
    if drive_id not in vols:
        # a device path (/dev/sdb) works too
        for own, vs in vols.items():
            if any(v.get_block().props.device.startswith(drive_id) for v in vs if drive_id.startswith("/dev/")):
                return own, vs
        fail("no such drive (already removed?)")
    return drive_id, vols[drive_id]


def cmd_eject(drive_id):
    m = Model()
    drive_id, vols = find_drive(m, drive_id)
    info = drive_info(m, drive_id, vols)
    label = info["label"]
    # 1. unmount everything — this is the step that writes out what is still
    #    cached in RAM; it can take a while after a big copy
    for o in vols:
        unmount_obj(m, o, label)
    # 2. lock unlocked encrypted containers
    for o in vols:
        enc = o.get_encrypted()
        if enc is not None and m.cleartext_of(o) is not None:
            clear = m.cleartext_of(o)
            unmount_obj(m, clear, label)
            try:
                enc.call_lock_sync(NO_ASK, None)
            except GLib.Error as e:
                fail(e.message.split(": ", 1)[-1], f"Couldn't lock {label}")
    # 3. power it off (LED goes out) / eject the medium / detach the image
    o = m.obj(drive_id)
    d = o.get_drive() if o else None
    note = ""
    try:
        if d is None:
            o.get_loop().call_delete_sync(NO_ASK, None)
            print(json.dumps({"ok": True, "msg": f"{label} detached"}), flush=True)
            notify(f"{label} detached", "The disk image is closed.", icon="media-eject", key=label)
            return
        if d.props.can_power_off:
            d.call_power_off_sync(NO_ASK, None)
        elif d.props.ejectable:
            d.call_eject_sync(NO_ASK, None)
    except GLib.Error as e:
        # unmounted already = safe; power-off is the nice-to-have part
        log("power off/eject failed:", e.message)
        note = " (it stays powered: this reader can't be switched off)"
    print(json.dumps({"ok": True, "msg": f"Safe to remove {label}"}), flush=True)
    notify(f"Safe to remove {label}", "Everything is written. You can unplug it now." + note,
           icon="media-eject", key=label)


def cmd_unmount(dev):
    m = Model()
    for vs in m.volumes().values():
        for o in vs:
            if o.get_block().props.device == dev or o.get_object_path() == dev:
                label = o.get_block().props.id_label or os.path.basename(dev)
                unmount_obj(m, o, label)
                print(json.dumps({"ok": True, "msg": f"{label} unmounted"}), flush=True)
                return
    fail("no such volume")


def cmd_mount(dev, open_after=False):
    m = Model()
    for vs in m.volumes().values():
        for o in vs:
            if o.get_block().props.device == dev or o.get_object_path() == dev:
                fs = o.get_filesystem()
                if fs is None:
                    fail("not a filesystem")
                mounts = list(fs.props.mount_points)
                mp = mounts[0] if mounts else ""
                if not mp:
                    try:
                        mp = fs.call_mount_sync(NO_ASK, None)
                    except GLib.Error as e:
                        fail(e.message.split(": ", 1)[-1], "Couldn't mount " + os.path.basename(dev))
                print(json.dumps({"ok": True, "msg": mp}), flush=True)
                if open_after:
                    cmd_open(mp)
                return
    fail("no such volume")


def cmd_unlock(dev):
    # udisksctl asks for the passphrase on the terminal; the watcher then
    # mounts the unlocked volume like any other
    script = (f'udisksctl unlock -b "$1" && echo && echo "Unlocked — it mounts by itself." '
              f'|| {{ echo; read -r -p "Enter to close " _; }}; sleep 1')
    subprocess.Popen(["ghostty", "--gtk-single-instance=false", "--title=Unlock drive",
                      "-e", "sh", "-c", script, "sh", dev], start_new_session=True,
                     stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def cmd_open(path):
    subprocess.Popen(["ghostty", "--gtk-single-instance=false", "--class=com.samrudh.yazi",
                      "-e", YAZI, path], start_new_session=True,
                     stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def main():
    a = sys.argv[1:]
    if not a or a[0] == "watch":
        cmd_watch()
    elif a[0] == "state":
        print(json.dumps(state(Model()), indent=2, ensure_ascii=False))
    elif a[0] == "eject" and len(a) > 1:
        cmd_eject(a[1])
    elif a[0] == "unmount" and len(a) > 1:
        cmd_unmount(a[1])
    elif a[0] == "mount" and len(a) > 1:
        cmd_mount(a[1], open_after="--open" in a)
    elif a[0] == "unlock" and len(a) > 1:
        cmd_unlock(a[1])
    elif a[0] == "open" and len(a) > 1:
        cmd_open(a[1])
    else:
        print(__doc__)
        sys.exit(2)


if __name__ == "__main__":
    main()
