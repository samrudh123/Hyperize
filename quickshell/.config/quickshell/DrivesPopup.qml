// The drives panel above the bottom bar's drives pill: every plugged-in
// pendrive / SD card / USB disk / disk image, how full it is, and safe
// removal. Data and actions: Drives.qml (hypr/drives.py).
//
//   card     the drive's glyph, label, model · size; Open (yazi) · Eject.
//            One row per volume under it: filesystem, a usage bar, and
//            mount / unmount (or unlock, for an encrypted one)
//   eject    unmounts everything (writing out what is still in RAM — can
//            take a while after a big copy: the card says so), then powers
//            the drive off. Busy → the card names the apps holding it.
//
// Opened by the pill's click and `qs ipc call bottombar menu drives`.
import QtQuick
import Quickshell

PanelPopup {
    id: pop

    edge: Edges.Top
    panelWidth: 420

    readonly property var drives: Drives.drives
    function stage(k) { return Math.max(0, Math.min(1, (pop.intro - k * 0.13) / (1 - k * 0.13))); }

    // the last drive ejected and gone: show the ✓ a moment, then close
    Timer { id: autoClose; interval: 1600; onTriggered: if (!Drives.any) pop.close() }
    Connections {
        target: Drives
        function onCountChanged() { if (Drives.count === 0 && pop.isOpen) autoClose.restart(); }
    }

    Column {
        width: parent.width
        spacing: 12

        // ── header ──────────────────────────────────────────────────────────
        Item {
            width: parent.width
            height: 52
            opacity: pop.stage(0)
            transform: Translate { y: 12 * (1 - pop.stage(0)) }

            Rectangle {
                id: hbadge
                anchors.verticalCenter: parent.verticalCenter
                width: 44
                height: 44
                radius: 14
                color: Theme.alpha(pop.tint, 0.16)
                Text {
                    anchors.centerIn: parent
                    text: "\u{f129e}"
                    color: pop.tint
                    font.family: Theme.font
                    font.pixelSize: 22
                }
            }
            Column {
                anchors { left: hbadge.right; leftMargin: 12; right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: 3
                Text {
                    text: "Drives"
                    color: Theme.text
                    font.family: Theme.font
                    font.pixelSize: 16
                    font.weight: Font.Bold
                }
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: Drives.lastOk ? "\u{f012c}  " + Drives.lastOk + (Drives.lastOk.startsWith("Safe") ? " — unplug it now" : "")
                        : pop.drives.length === 0 ? "Nothing plugged in"
                        : pop.drives.length + (pop.drives.length === 1 ? " drive" : " drives") + "  ·  eject before unplugging"
                    color: Drives.lastOk ? Theme.green : Theme.overlay1
                    font.family: Theme.font
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                }
            }
        }

        // ── drives ──────────────────────────────────────────────────────────
        Flickable {
            id: flick
            width: parent.width
            height: Math.min(contentHeight, 380)
            contentHeight: cards.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height
            opacity: pop.stage(1)
            transform: Translate { y: 14 * (1 - pop.stage(1)) }

            Column {
                id: cards
                width: flick.width
                spacing: 8

                Repeater {
                    model: pop.drives
                    delegate: Rectangle {
                        id: card
                        required property var modelData
                        readonly property var d: modelData
                        readonly property string busy: Drives.busy[d.id] || ""
                        readonly property string err: Drives.msg[d.id] || ""
                        readonly property bool single: d.vols.length === 1
                        onBusyChanged: if (busy !== "eject") glyphText.opacity = 1   // the pulse stops mid-fade
                        width: cards.width
                        height: cardCol.height + 20
                        radius: 12
                        color: Theme.alpha(Theme.surface0, 0.5)
                        border.width: 1
                        border.color: Theme.alpha(err ? Theme.red : busy === "eject" ? Theme.yellow : pop.tint, 0.35)

                        Column {
                            id: cardCol
                            x: 10
                            y: 10
                            width: parent.width - 20
                            spacing: 8

                            // the drive
                            Item {
                                width: parent.width
                                height: 40
                                Rectangle {
                                    id: badge
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 38
                                    height: 38
                                    radius: 11
                                    color: Theme.alpha(card.busy === "eject" ? Theme.yellow : pop.tint, 0.16)
                                    Text {
                                        id: glyphText
                                        anchors.centerIn: parent
                                        text: Drives.glyph(card.d)
                                        color: card.busy === "eject" ? Theme.yellow : pop.tint
                                        font.family: Theme.font
                                        font.pixelSize: 18
                                        SequentialAnimation on opacity {
                                            running: card.busy === "eject"
                                            loops: Animation.Infinite
                                            NumberAnimation { to: 0.35; duration: 600; easing.type: Easing.InOutSine }
                                            NumberAnimation { to: 1; duration: 600; easing.type: Easing.InOutSine }
                                        }
                                    }
                                }
                                Column {
                                    anchors { left: badge.right; leftMargin: 11; right: btns.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                                    spacing: 2
                                    Text {
                                        width: parent.width
                                        elide: Text.ElideRight
                                        text: card.d.label
                                        color: Theme.text
                                        font.family: Theme.font
                                        font.pixelSize: 13
                                        font.weight: Font.Bold
                                    }
                                    Text {
                                        width: parent.width
                                        elide: Text.ElideRight
                                        text: card.busy === "eject" ? "Ejecting — finishing writes, don't unplug yet…"
                                            : card.busy === "mount" ? "Mounting…"
                                            : card.busy === "unmount" ? "Unmounting…"
                                            : (card.d.name !== card.d.label ? card.d.name + "  ·  " : "") + Drives.human(card.d.size)
                                        color: card.busy === "eject" ? Theme.yellow : Theme.overlay1
                                        font.family: Theme.font
                                        font.pixelSize: 10
                                    }
                                }
                                Row {
                                    id: btns
                                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                    spacing: 4
                                    IconBtn {
                                        size: 30
                                        iconSize: 14
                                        enabled: !card.busy
                                        icon: "\u{f0770}"               // md-folder_open
                                        tip: Drives.mounted(card.d) ? "Open in yazi" : "Mount and open"
                                        tipEdge: Edges.Top
                                        onClicked: { pop.close(); Drives.openDrive(card.d); }
                                    }
                                    IconBtn {
                                        size: 30
                                        iconSize: 14
                                        enabled: !card.busy
                                        icon: "\u{f01ea}"               // md-eject
                                        text: "Eject"
                                        tip: card.d.kind === "image" ? "Unmount and detach the image"
                                           : "Finish writing, unmount and power it off — then unplug"
                                        tipEdge: Edges.Top
                                        onClicked: Drives.eject(card.d.id)
                                    }
                                }
                            }

                            // why the last eject failed
                            Text {
                                visible: card.err !== ""
                                width: parent.width
                                wrapMode: Text.Wrap
                                text: "\u{f0028}  Can't eject: " + card.err + ". Close it (or cd out) and eject again — nothing was lost."
                                color: Theme.red
                                font.family: Theme.font
                                font.pixelSize: 11
                            }

                            // its volumes
                            Repeater {
                                model: card.d.vols
                                delegate: Item {
                                    id: vol
                                    required property var modelData
                                    readonly property var v: modelData
                                    readonly property real frac: v.total > 0 ? v.used / v.total : 0
                                    width: cardCol.width
                                    height: 34

                                    Text {
                                        id: vtext
                                        anchors { left: parent.left; right: vbtn.left; rightMargin: 8; top: parent.top; topMargin: 1 }
                                        elide: Text.ElideRight
                                        text: (card.single ? "" : (vol.v.label || vol.v.dev.replace("/dev/", "")) + "  ·  ")
                                            + (vol.v.locked ? "\u{f033e}  encrypted, locked"
                                               : (vol.v.fs || "?") + (vol.v.ro ? " (read-only)" : "") + "  ·  "
                                                 + (vol.v.mount ? Drives.human(vol.v.total - vol.v.used) + " free of " + Drives.human(vol.v.total)
                                                                : "not mounted"))
                                        color: vol.v.mount ? Theme.subtext0 : Theme.overlay1
                                        font.family: Theme.font
                                        font.pixelSize: 11
                                    }
                                    Rectangle {                     // usage bar
                                        anchors { left: parent.left; right: vbtn.left; rightMargin: 8; bottom: parent.bottom; bottomMargin: 5 }
                                        height: 5
                                        radius: 3
                                        color: Theme.alpha(Theme.surface2, 0.5)
                                        visible: vol.v.mount !== ""
                                        Rectangle {
                                            width: Math.max(height, parent.width * vol.frac)
                                            height: parent.height
                                            radius: 3
                                            color: vol.frac > 0.9 ? Theme.red : vol.frac > 0.75 ? Theme.yellow : pop.tint
                                            Behavior on width { NumberAnimation { duration: Theme.fast } }
                                        }
                                    }
                                    IconBtn {
                                        id: vbtn
                                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                        size: 26
                                        iconSize: 12
                                        enabled: !card.busy
                                        icon: vol.v.locked ? "\u{f033f}" : vol.v.mount ? "\u{f104c}" : "\u{f104b}"
                                        tip: vol.v.locked ? "Unlock (asks for the passphrase in a terminal)"
                                           : vol.v.mount ? "Unmount only (stays plugged in, not powered off)"
                                           : "Mount"
                                        tipEdge: Edges.Top
                                        onClicked: {
                                            if (vol.v.locked) { pop.close(); Drives.unlock(vol.v.dev); }
                                            else if (vol.v.mount) Drives.unmount(card.d.id, vol.v.dev);
                                            else Drives.mount(card.d.id, vol.v.dev, false);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                Text {
                    visible: pop.drives.length === 0
                    width: parent.width
                    height: 60
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: Drives.lastOk ? "Unplug it whenever you like" : "Plug in a pendrive — it mounts by itself"
                    color: Theme.overlay0
                    font.family: Theme.font
                    font.pixelSize: 12
                }
            }
        }

        // ── footer ──────────────────────────────────────────────────────────
        Row {
            spacing: 8
            opacity: pop.stage(2)
            IconBtn {
                icon: "\u{f02ca}"
                text: "Disks"
                tip: "GNOME Disks — format, check, partition"
                tipEdge: Edges.Top
                onClicked: { pop.close(); Quickshell.execDetached(["gnome-disks"]); }
            }
        }
    }
}
