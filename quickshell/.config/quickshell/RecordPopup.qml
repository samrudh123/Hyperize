// The capture panel (Serpantinum-style) under the top bar's camera pill
// (RecordPill.qml) — right-click it. Screenshots (screenshot.sh) and
// recording (screen-record.py: wf-recorder, or OBS while OBS is open).
//
//   header   camera orb (red and pulsing while recording) · state · time
//            (idle: "screenshots / recordings ask where to save", two lines)
//   stop     while recording: a big stop card with the running time
//   shoot    Region · Window · Screen
//   record   Screen · Region · Window (wf-recorder) · Audio (sound only,
//            ffmpeg → .m4a) · In OBS (when OBS is open)
//   sound    Desktop · Microphone · None (wf-recorder; OBS has its own mixer)
//   footer   Open OBS · Recordings folder
//
// Window (either row) swaps the panel's content for a window picker: a card
// per window — a live picture for those on a workspace that is on screen
// (toplevel capture; one on a hidden workspace would come back blank, see
// WorkspacePicker "window stills"), else the app icon — with its title and
// workspace. Picking one focuses it (its workspace comes on screen) and
// shoots / records it once the panel is gone: screenshot.sh window ADDRESS,
// screen-record.py start window ADDRESS. Esc / Back returns to the panel.
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

PanelPopup {
    id: pop

    property var rec: null                    // the RecordPill (st, run(), shot(), clock())
    edge: Edges.Bottom
    panelWidth: 440
    pad: 16

    readonly property bool recording: !!rec && rec.recording
    readonly property var st: rec ? rec.st : ({})
    tint: recording ? (st.state === "paused" ? Theme.yellow : Theme.red) : Theme.flamingo

    // Screen and window captures wait until the panel is really gone: the
    // card's fade-out (200 ms) and then the window unmapping, plus a beat for
    // the compositor to present a frame without it — otherwise grim caught
    // the panel mid-fade. Windows too: grim -g / wf-recorder -g take the
    // window's box off the screen, and the card hangs down over the top of
    // the window under it (window shots came out with the panel's camera
    // header in them). Region goes straight away (slurp waits for the drag).
    property var pending: null                // what to run once the panel is gone
    function afterClose(fn) {
        pending = fn;
        close();
        screenFallback.restart();
    }
    function shot(mode) {
        if (mode === "region") { close(); rec.shot(mode); }
        else afterClose(() => rec.shot(mode));
    }
    function firePending() {
        if (!pending) return;
        const fn = pending;
        pending = null;
        screenFallback.stop();
        fn();
    }
    onShownChanged: if (!shown && pending) screenAfterHide.restart()
    onOpened: { pending = null; picking = ""; screenAfterHide.stop(); screenFallback.stop(); }
    Timer { id: screenAfterHide; interval: 200; onTriggered: pop.firePending() }
    Timer { id: screenFallback; interval: 900; onTriggered: pop.firePending() }   // if `shown` never flips

    // ── window picker ───────────────────────────────────────────────────────
    property string picking: ""               // "shot" | "record" while it is up
    property var pickWins: []                 // taken when it opens; no reshuffling
    readonly property color pickTint: picking === "record" ? Theme.red : Theme.flamingo
    property real pickFade: 1
    NumberAnimation { id: pickIn; target: pop; property: "pickFade"; from: 0; to: 1; duration: 260; easing.type: Easing.OutCubic }
    function onScreen(t) { return !!t && !!t.workspace && t.workspace.id > 0 && t.workspace.active; }
    // windows on screen first, then most recently focused first
    function windowList() {
        return Hyprland.toplevels.values
            .filter(t => t.workspace && t.workspace.id > 0)
            .sort((a, b) => (onScreen(b) - onScreen(a))
                || ((a.lastIpcObject.focusHistoryID ?? 999) - (b.lastIpcObject.focusHistoryID ?? 999)));
    }
    function startPick(kind) {
        const kb = !!focusedInside();         // came from the keyboard: put it on the first card
        Hyprland.refreshToplevels();
        picking = kind;
        pickWins = windowList();
        winFlick.contentY = 0;
        pickIn.restart();
        if (kb) pickFocus.restart();
    }
    function stopPick() {
        picking = "";
        pop.card.forceActiveFocus();
    }
    function pickWindow(t) {
        const addr = t.address;
        if (picking === "record") afterClose(() => rec.run("start window " + addr));
        else afterClose(() => rec.shot("window " + addr));
    }
    escapeAction: () => {
        if (!picking) return false;
        stopPick();
        return true;
    }
    Timer {
        id: pickFocus
        interval: 60
        onTriggered: { const c = winRep.itemAt(0); if (c) pop.kbFocus(c); }
    }
    // Recordings the same: started (Screen, In OBS) or stopped (the stop
    // card) right away, their first / last frames had the panel fading out
    // in them. Region (slurp first) and Audio (no picture) go straight away.
    function record(args) {
        if (args === "start region" || args === "start audio") { close(); rec.run(args); }
        else afterClose(() => rec.run(args));
    }

    function stage(k) { return Math.max(0, Math.min(1, (pop.intro - k * 0.12) / (1 - k * 0.12))); }

    component Tile: Rectangle {
        id: tile
        property string glyph
        property string label
        property color tint: Theme.flamingo
        readonly property color panelTint: tint       // its focus ring (Theme.tintOf)
        property bool enabled_: true
        signal activated()
        readonly property bool lit: enabled_ && (tma.containsMouse || activeFocus || BarState.kbItem === tile)
        activeFocusOnTab: enabled_ && visible
        function kbActivate() { if (enabled_) activated(); }
        Keys.onPressed: ev => {
            if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter || ev.key === Qt.Key_Space) { kbActivate(); ev.accepted = true; }
        }
        height: 74
        radius: 14
        opacity: enabled_ ? 1 : 0.4
        color: lit ? Theme.alpha(tint, 0.2) : Theme.alpha(Theme.surface1, 0.45)
        border.width: 1
        border.color: Theme.alpha(tint, lit ? 0.6 : 0.15)
        Behavior on color { ColorAnimation { duration: Theme.fast } }
        scale: tma.pressed ? 0.95 : 1
        Behavior on scale { NumberAnimation { duration: 110 } }
        Column {
            anchors.centerIn: parent
            spacing: 5
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: tile.glyph; color: tile.tint; font.family: Theme.font; font.pixelSize: 22 }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: tile.label; color: Theme.text; font.family: Theme.font; font.pixelSize: 11; font.weight: Font.DemiBold }
        }
        MouseArea {
            id: tma
            anchors.fill: parent
            hoverEnabled: true
            enabled: tile.enabled_
            cursorShape: Qt.PointingHandCursor
            onClicked: tile.activated()
        }
        FocusRing {}
    }

    Column {
        width: parent.width
        spacing: 14

        // ── header ──────────────────────────────────────────────────────────
        Row {
            spacing: 12
            opacity: pop.stage(0)
            Item {
                width: 48
                height: 48
                Rectangle {
                    anchors.fill: parent
                    radius: 24
                    color: Theme.alpha(pop.tint, 0.18)
                    border.width: 2
                    border.color: Theme.alpha(pop.tint, 0.5)
                    SequentialAnimation on scale {
                        running: pop.isOpen && pop.recording && pop.st.state !== "paused"
                        loops: Animation.Infinite
                        NumberAnimation { to: 1.1; duration: 700; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 1.0; duration: 700; easing.type: Easing.InOutSine }
                    }
                }
                Text {
                    anchors.centerIn: parent
                    text: pop.recording ? "\u{f044a}" : "\u{f0d5d}"
                    color: pop.tint
                    font.family: Theme.font
                    font.pixelSize: 22
                }
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                Text {
                    text: pop.recording ? "Recording" + (pop.st.backend === "obs" ? " in OBS" : pop.st.mode === "audio" ? " audio" : "") : "Capture"
                    color: Theme.text
                    font.family: Theme.font
                    font.pixelSize: 17
                    font.weight: Font.Bold
                }
                Text {
                    text: pop.picking ? "pick a window to " + (pop.picking === "record" ? "record" : "screenshot")
                        : pop.recording ? (pop.st.state === "paused" ? "paused · " : "") + (pop.rec ? pop.rec.clock(pop.st.elapsed || 0) : "")
                        : "screenshots ask where to save"
                    color: pop.recording && !pop.picking ? pop.tint : Theme.overlay1
                    font.family: Theme.font
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                }
                // its own line: side by side it ran past the panel's edge
                Text {
                    visible: !pop.recording && !pop.picking
                    text: "recordings ask where to save when you stop"
                    color: Theme.overlay1
                    font.family: Theme.font
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                }
            }
        }

        // ── window picker ───────────────────────────────────────────────────
        Item {
            visible: pop.picking !== ""
            width: parent.width
            height: 30
            readonly property color panelTint: pop.pickTint
            opacity: pop.pickFade
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: (pop.picking === "record" ? "RECORD" : "SCREENSHOT") + "  ·  WINDOW"
                color: Theme.overlay1
                font.family: Theme.font
                font.pixelSize: 10
                font.weight: Font.Bold
                font.letterSpacing: 1.2
            }
            IconBtn {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                size: 30
                icon: "\u{f004d}"                       // arrow-left
                text: "Back"
                tip: "Back to capture (Esc)"
                onClicked: pop.stopPick()
            }
        }
        Flickable {
            id: winFlick
            visible: pop.picking !== "" && pop.pickWins.length > 0
            width: parent.width
            // three rows, then it scrolls
            height: Math.min(contentHeight, 3 * 146 + 2 * winGrid.spacing + 6)
            contentHeight: winGrid.height + 6
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            readonly property color panelTint: pop.pickTint
            opacity: pop.pickFade
            transform: Translate { y: 10 * (1 - pop.pickFade) }
            function ensureVisible(it) {
                const y = it.mapToItem(winGrid, 0, 0).y + winGrid.y;
                if (y - 3 < contentY) contentY = Math.max(0, y - 3);
                else if (y + it.height + 3 > contentY + height) contentY = y + it.height + 3 - height;
            }
            Grid {
                id: winGrid
                x: 3
                y: 3
                width: winFlick.width - 6
                columns: 2
                spacing: 8
                Repeater {
                    id: winRep
                    model: pop.pickWins
                    CaptureWinCard { panel: pop; grid: winGrid; flick: winFlick }
                }
            }
        }
        Text {
            visible: pop.picking !== "" && pop.pickWins.length === 0
            width: parent.width
            topPadding: 18
            bottomPadding: 18
            horizontalAlignment: Text.AlignHCenter
            text: "No windows open"
            color: Theme.overlay1
            font.family: Theme.font
            font.pixelSize: 12
            font.weight: Font.DemiBold
        }

        // ── recording: stop ─────────────────────────────────────────────────
        Rectangle {
            id: stopCard
            visible: pop.recording && !pop.picking
            width: parent.width
            height: 64
            radius: 16
            readonly property bool lit: sma.containsMouse || activeFocus || BarState.kbItem === stopCard
            activeFocusOnTab: visible
            function kbActivate() { pop.record("stop"); }
            Keys.onPressed: ev => {
                if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter || ev.key === Qt.Key_Space) { kbActivate(); ev.accepted = true; }
            }
            color: lit ? pop.tint : Theme.alpha(pop.tint, 0.22)
            Behavior on color { ColorAnimation { duration: Theme.fast } }
            Row {
                anchors.centerIn: parent
                spacing: 12
                Text { anchors.verticalCenter: parent.verticalCenter; text: "\u{f04db}"; color: stopCard.lit ? Theme.crust : pop.tint; font.family: Theme.font; font.pixelSize: 24 }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Stop recording  ·  " + (pop.rec ? pop.rec.clock(pop.st.elapsed || 0) : "")
                    color: stopCard.lit ? Theme.crust : Theme.text
                    font.family: Theme.font
                    font.pixelSize: 14
                    font.weight: Font.Bold
                }
            }
            MouseArea {
                id: sma
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: pop.record("stop")
            }
            FocusRing {}
        }

        // ── screenshot ──────────────────────────────────────────────────────
        Column {
            visible: !pop.picking
            width: parent.width
            spacing: 6
            opacity: pop.stage(1)
            transform: Translate { y: 12 * (1 - pop.stage(1)) }
            Text { text: "SCREENSHOT"; color: Theme.overlay1; font.family: Theme.font; font.pixelSize: 10; font.weight: Font.Bold; font.letterSpacing: 1.2 }
            Row {
                id: shotRow
                width: parent.width
                spacing: 8
                Tile { width: (shotRow.width - 16) / 3; glyph: "\u{f019f}"; label: "Region"; onActivated: pop.shot("region") }
                Tile { width: (shotRow.width - 16) / 3; glyph: "\u{f05b2}"; label: "Window"; onActivated: pop.startPick("shot") }
                Tile { width: (shotRow.width - 16) / 3; glyph: "\u{f0379}"; label: "Screen"; onActivated: pop.shot("screen") }
            }
        }

        // ── record ──────────────────────────────────────────────────────────
        Column {
            visible: !pop.recording && !pop.picking
            width: parent.width
            spacing: 6
            // red section: its Sound switch's focus ring too
            readonly property color panelTint: Theme.red
            opacity: pop.stage(2)
            transform: Translate { y: 12 * (1 - pop.stage(2)) }
            Text { text: "RECORD"; color: Theme.overlay1; font.family: Theme.font; font.pixelSize: 10; font.weight: Font.Bold; font.letterSpacing: 1.2 }
            Row {
                id: recRow
                width: parent.width
                spacing: 8
                readonly property int n: pop.st.obs ? 5 : 4
                Tile { width: (recRow.width - (recRow.n - 1) * 8) / recRow.n; tint: Theme.red; glyph: "\u{f0379}"; label: "Screen"; enabled_: pop.st.wf !== false; onActivated: pop.record("start screen") }
                Tile { width: (recRow.width - (recRow.n - 1) * 8) / recRow.n; tint: Theme.red; glyph: "\u{f019f}"; label: "Region"; enabled_: pop.st.wf !== false; onActivated: pop.record("start region") }
                Tile { width: (recRow.width - (recRow.n - 1) * 8) / recRow.n; tint: Theme.red; glyph: "\u{f05b2}"; label: "Window"; enabled_: pop.st.wf !== false; onActivated: pop.startPick("record") }
                // sound only — from what the Sound row picks (None = Desktop)
                Tile {
                    width: (recRow.width - (recRow.n - 1) * 8) / recRow.n
                    tint: Theme.red
                    glyph: "\u{f036c}"                  // md-microphone_variant
                    label: "Audio"
                    onActivated: pop.record("start audio")
                }
                Tile {
                    visible: pop.st.obs === true
                    width: (recRow.width - (recRow.n - 1) * 8) / recRow.n
                    tint: Theme.red
                    glyph: "\u{f0bdc}"
                    label: "In OBS"
                    enabled_: pop.st.obsReachable === true
                    onActivated: pop.record("obs start")
                }
            }
            // wf-recorder's sound (OBS uses its own mixer)
            Item {
                width: parent.width
                height: 32
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "\u{f057e}  Sound"
                    color: Theme.subtext0
                    font.family: Theme.font
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                }
                Segmented {
                    anchors.right: parent.right
                    width: 290
                    height: 30
                    readonly property var ids: ["desktop", "mic", "none"]
                    options: ["Desktop", "Microphone", "None"]
                    currentIndex: Math.max(0, ids.indexOf(pop.st.audio || "desktop"))
                    accent: Theme.red
                    onSelected: i => {
                        pop.rec.st = Object.assign({}, pop.rec.st, { audio: ids[i] });
                        pop.rec.run("audio " + ids[i]);
                    }
                }
            }
        }

        // ── footer ──────────────────────────────────────────────────────────
        Row {
            visible: !pop.picking
            spacing: 8
            opacity: pop.stage(3)
            IconBtn {
                visible: !pop.st.obs
                icon: "\u{f0bdc}"
                text: "Open OBS"
                onClicked: { pop.close(); Theme.exec(Theme.hypr + "/focus-or-launch.sh obsproject /usr/bin/obs"); }
            }
            IconBtn {
                icon: "\u{f19fb}"
                text: "Recordings folder"
                // yazi in grid view (thumbnails)
                onClicked: { pop.close(); Theme.exec(Theme.home + "/.config/yazi/grid-open.sh " + Theme.home + "/Videos/Recordings"); }
            }
        }
    }
}
