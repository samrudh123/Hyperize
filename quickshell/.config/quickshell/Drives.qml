pragma Singleton
// (pragma first: Quickshell stops scanning for it at the first "{")

// Pendrives, SD cards, USB disks and attached disk images — the one place
// that runs hypr/drives.py watch (it is also the AUTOMOUNTER, so it must not
// run once per bar). DrivesPill (one per bottom bar) and DrivesPopup read it.
//
//   drives    [{ id, name, label, kind usb|sd|disk|optical|image, size,
//                canPowerOff, ejectable,
//                vols: [{ dev, label, fs, size, mount, used, total, ro,
//                         encrypted, locked }] }]
//   busy      { driveId: "eject" | "unmount" | "mount" } while one runs
//   msg       { driveId: "in use by yazi (1234)" } — the last failure, shown
//             on the drive's card until the next try
//   eject(id) · unmount(id, dev) · mount(id, dev, open) · unlock(dev) · open(path)
//   `qs ipc call drives list | eject [LABEL] | open [LABEL]`
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string script: Theme.hypr + "/drives.py"
    property var drives: []
    property var busy: ({})
    property var msg: ({})
    property string lastOk: ""                // "Safe to remove KINGSTON" (a moment)
    Timer { id: okFade; interval: 4000; onTriggered: root.lastOk = "" }
    readonly property int count: drives.length
    readonly property bool any: count > 0

    function human(n) {
        n = Number(n) || 0;
        const u = ["B", "KB", "MB", "GB", "TB"];
        let i = 0;
        while (n >= 1000 && i < u.length - 1) { n /= 1000; i++; }
        return (n >= 100 || i === 0 ? n.toFixed(0) : n.toFixed(1)) + " " + u[i];
    }
    function mounted(d) { return d.vols.some(v => v.mount !== ""); }
    function firstMount(d) { const v = d.vols.find(v => v.mount !== ""); return v ? v.mount : ""; }
    function glyph(d) {
        return d.kind === "sd" ? "\u{f07dc}" : d.kind === "optical" ? "\u{f05ee}"
             : d.kind === "image" ? "\u{f05ee}" : d.kind === "disk" ? "\u{f02ca}" : "\u{f129e}";
    }

    function setBusy(id, what) {
        const b = Object.assign({}, busy);
        if (what) b[id] = what; else delete b[id];
        busy = b;
    }
    function setMsg(id, text) {
        const m = Object.assign({}, msg);
        if (text) m[id] = text; else delete m[id];
        msg = m;
    }

    // one action at a time per drive; its JSON answer ends up in `msg`
    Component {
        id: actionComp
        Process {
            id: p
            property string driveId
            property string what
            stdout: StdioCollector {
                onStreamFinished: {
                    let r = null;
                    try { r = JSON.parse(text.trim().split("\n").pop()); } catch (e) {}
                    root.setMsg(p.driveId, r && !r.ok ? r.msg : "");
                    if (r && r.ok && p.what === "eject") { root.lastOk = r.msg; okFade.restart(); }
                }
            }
            onExited: { root.setBusy(p.driveId, ""); p.destroy(); }
        }
    }
    function run(id, what, args) {
        if (busy[id]) return;
        setBusy(id, what);
        setMsg(id, "");
        const p = actionComp.createObject(root, { driveId: id, what: what, command: ["/usr/bin/python3", script].concat(args) });
        p.running = true;
    }
    function eject(id) { run(id, "eject", ["eject", id]); }
    function unmount(id, dev) { run(id, "unmount", ["unmount", dev]); }
    function mount(id, dev, andOpen) { run(id, "mount", ["mount", dev].concat(andOpen ? ["--open"] : [])); }
    function unlock(dev) { Quickshell.execDetached(["/usr/bin/python3", script, "unlock", dev]); }
    function open(path) { if (path) Quickshell.execDetached(["/usr/bin/python3", script, "open", path]); }
    // the drive's first volume: open it, mounting it first if needed
    function openDrive(d) {
        const m = firstMount(d);
        if (m) { open(m); return; }
        const v = d.vols.find(v => !v.locked);
        if (v) mount(d.id, v.dev, true);
        else if (d.vols.length) unlock(d.vols[0].dev);
    }

    // `qs ipc call drives list` · `… eject [LABEL]` (no label: every drive)
    // · `… open [LABEL]` — for keybinds and scripts
    IpcHandler {
        target: "drives"
        function list(): string { return JSON.stringify(root.drives); }
        function eject(which: string): void {
            for (const d of root.drives) if (!which || d.label === which || d.id === which) root.eject(d.id);
        }
        function open(which: string): void {
            const d = root.drives.find(d => !which || d.label === which || d.id === which);
            if (d) root.openDrive(d);
        }
    }

    Process {
        id: watcher
        running: true
        command: ["/usr/bin/python3", root.script, "watch"]
        stdout: SplitParser {
            onRead: line => {
                try {
                    root.drives = JSON.parse(line).drives || [];
                    // forget messages of drives that are gone
                    const ids = root.drives.map(d => d.id);
                    for (const k in root.msg) if (!ids.includes(k)) root.setMsg(k, "");
                } catch (e) {}
            }
        }
        onExited: again.restart()
    }
    Timer { id: again; interval: 5000; onTriggered: watcher.running = true }
}
