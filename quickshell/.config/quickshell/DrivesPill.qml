// Drives: pendrives, SD cards, USB disks, attached disk images. Hidden while
// none is plugged in. Data + actions: Drives.qml (hypr/drives.py, which also
// mounts each new one on plug-in).
//
//   click: the drives panel (DrivesPopup: each drive, free space, Open,
//          Eject = safe removal) · right-click: open the drive in yazi ·
//          middle-click: eject it (with several plugged in: the panel)
//
// Glyph + count when more than one; yellow while an eject is finishing its
// writes, red when the last one failed (busy — the tooltip says who).
import QtQuick
import Quickshell

Pill {
    id: dp

    readonly property var drives: Drives.drives
    readonly property bool ejecting: Object.keys(Drives.busy).some(k => Drives.busy[k] === "eject")
    readonly property bool failed: Object.keys(Drives.msg).length > 0

    shown: Drives.any
    label: (drives.length ? Drives.glyph(drives[0]) : "\u{f129e}") + (drives.length > 1 ? " " + drives.length : "")
    fg: failed ? Theme.red : ejecting ? Theme.yellow : Theme.accent
    fillHover: true
    padLeft: 10
    padRight: 10
    marginH: 2
    tipEdge: Edges.Top
    tip: {
        const dim = s => "<font color='" + Theme.overlay2 + "'>" + s + "</font>";
        let t = "<b>Drives</b>";
        for (const d of drives) {
            t += "<br>" + Drives.glyph(d) + " " + d.label + "&nbsp;&nbsp;";
            if (Drives.busy[d.id] === "eject") t += dim("ejecting — finishing writes…");
            else if (Drives.msg[d.id]) t += "<font color='" + Theme.red + "'>" + Drives.msg[d.id] + "</font>";
            else {
                const v = d.vols.find(v => v.mount);
                t += dim(v ? Drives.human(v.total - v.used) + " free of " + Drives.human(v.total)
                           : d.vols.some(v => v.locked) ? "locked" : "not mounted");
            }
        }
        return t + "<br><br>" + dim("Eject before unplugging") + PillClicks.hintLine("drives");
    }

    function toggleMenu() { menu.toggle(); }

    pillId: "drives"                      // Settings › Pills
    onClicked: button => {
        PillClicks.dispatch("drives", button, {
            panel: () => menu.toggle(),
            open: () => { if (drives.length === 1) Drives.openDrive(drives[0]); else menu.toggle(); },
            eject: () => { if (drives.length === 1) Drives.eject(drives[0].id); else menu.toggle(); }
        });
    }

    DrivesPopup {
        id: menu
        pill: dp
    }
}
