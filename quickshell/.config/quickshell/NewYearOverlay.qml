// New Year, one per screen, all Jan 1: gold lights under the top bar's
// islands and confetti that lies on window tops and the bottom bar's islands
// until they move or close. Click-through, on TOP (under fullscreen windows,
// Settings and the pickers). See NewYearState.qml; where the ledges are comes
// from SeasonState (capList, ledgeList, lightList), as for the winter snow.
import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: win

    required property var modelData
    screen: modelData
    readonly property string mon: screen ? screen.name : ""
    readonly property bool fullscreenHere: SeasonState.fullscreenMons.indexOf(mon) >= 0
    readonly property color gold: "#ffcf5c"

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "qs-newyear"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    color: "transparent"
    mask: Region {}

    // ── lights ────────────────────────────────────────────────────────────
    property real clock: 0
    Timer {                                    // slow breathing: 5 fps will do
        interval: 200; repeat: true
        running: NewYearState.lights && !NewYearState.saver && !win.fullscreenHere
        onTriggered: win.clock += 0.2
    }
    Item {
        anchors.fill: parent
        opacity: NewYearState.lights ? 1 : 0
        visible: opacity > 0 && !win.fullscreenHere
        Behavior on opacity { NumberAnimation { duration: 1500 } }
        Repeater {
            model: SeasonState.lightList.filter(l => l.mon === win.mon)
            delegate: Item {
                id: strip
                required property var modelData
                x: modelData.x
                y: modelData.y - 3
                width: modelData.w
                height: 16
                readonly property real inset: Math.max(7, modelData.r * 0.8)
                readonly property int spans: Math.max(1, Math.round((width - 2 * inset) / 40))
                readonly property real span: (width - 2 * inset) / spans
                readonly property real sag: 5
                Canvas {
                    anchors.fill: parent
                    onWidthChanged: requestPaint()
                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        ctx.strokeStyle = Theme.light ? "rgba(140,105,40,0.9)" : "rgba(92,72,34,0.95)";
                        ctx.lineWidth = 1.2;
                        ctx.beginPath();
                        for (let i = 0; i < strip.spans; i++) {
                            const x0 = strip.inset + i * strip.span;
                            ctx.moveTo(x0, 0.5);
                            ctx.quadraticCurveTo(x0 + strip.span / 2, 2 * strip.sag, x0 + strip.span, 0.5);
                        }
                        ctx.stroke();
                    }
                }
                Repeater {
                    model: strip.spans * 3
                    delegate: Item {
                        id: bulb
                        required property int index
                        readonly property real u: [0.2, 0.5, 0.8][index % 3]
                        readonly property color c: index % 3 === 1 ? Theme.accent : win.gold
                        readonly property real phase: ((index * 104729) % 628) / 100
                        readonly property real glow: 0.62 + 0.38 * Math.sin(win.clock * (0.5 + 0.5 * ((index * 7919) % 97) / 97) + phase)
                        x: strip.inset + (Math.floor(index / 3) + u) * strip.span
                        y: 0.5 + 4 * strip.sag * u * (1 - u)
                        Rectangle {
                            width: 14; height: 14; radius: 7
                            x: -7; y: -4.5
                            color: Theme.alpha(bulb.c, (Theme.light ? 0.25 : 0.34) * bulb.glow)
                        }
                        Rectangle {
                            width: 4.4; height: 4.4; radius: 2.2
                            x: -2.2; y: 0.3
                            color: Theme.light ? Qt.darker(bulb.c, 1.1) : Qt.lighter(bulb.c, 0.8 + 0.4 * bulb.glow)
                            opacity: 0.55 + 0.45 * bulb.glow
                        }
                    }
                }
            }
        }
    }

    // ── confetti ──────────────────────────────────────────────────────────
    // A fixed pool of paper bits stepped by one timer while any is in the air
    // (no QtQuick.Particles: it segfaults, see WinterOverlay). A resting one
    // remembers its ledge and is let go when that moves, closes or leaves.
    readonly property int poolSize: 280
    property var bits: []                      // { i, x, y, vx, vy, age, spin, rot, w, h, ph, key, dx, base }
    property int nextSlot: 0
    readonly property var paper: [gold, Theme.accent, Theme.pink, Theme.sky, Theme.green, Theme.peach, Theme.mauve, gold]
    Item {
        anchors.fill: parent
        opacity: NewYearState.confetti ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 1500 } }
        Repeater {
            id: slots
            model: win.poolSize
            delegate: Rectangle {
                required property int index
                visible: false
                antialiasing: true
                radius: 1
                color: win.paper[index % win.paper.length]
            }
        }
    }
    // make: k → { x, y, vx, vy }
    function throwBits(n, make) {
        const add = [], taken = {};
        for (let k = 0; k < n; k++) {
            const i = nextSlot;
            nextSlot = (nextSlot + 1) % poolSize;
            taken[i] = true;
            add.push(Object.assign({ i: i, age: 0, rot: Math.random() * 360, spin: (Math.random() - 0.5) * 420,
                                     w: 6 + Math.random() * 4, h: 9 + Math.random() * 5, ph: Math.random() * 6.28,
                                     fall: 85 + Math.random() * 75, key: "" }, make(k)));
        }
        bits = bits.filter(b => !taken[b.i]).concat(add);
        stepper.start();
    }
    function cannons(n) {
        for (const side of [0, 1])
            throwBits(n, () => {
                const a = (62 + Math.random() * 26) * Math.PI / 180, v = 900 + Math.random() * 1700;
                return { x: side ? width - 4 : 4, y: height - 40,
                         vx: (side ? -1 : 1) * Math.cos(a) * v * 1.5, vy: -Math.sin(a) * v };
            });
    }
    function rain(n) {
        throwBits(n, () => ({ x: Math.random() * width, y: -10 - Math.random() * 500, vx: 0, vy: 90 }));
    }

    // every surface it can lie on here: [{ key, y, x (of the owner), segs }]
    function ledges() {
        const out = [];
        for (const c of SeasonState.capList)
            if (c.mon === mon) out.push({ key: c.key, x: c.x, y: c.y, segs: c.segs, p: 0.3 });
        for (const l of SeasonState.ledgeList)
            if (l.mon === mon) out.push({ key: l.key, x: l.x, y: l.y, segs: [[l.x + 5, l.x + l.w - 5]], p: 0.85 });
        return out;
    }
    function put(b, it) {
        it.x = b.x - b.w / 2;
        it.y = b.y - it.height / 2;
        it.rotation = b.rot;
    }
    Timer {
        id: stepper
        interval: 16; repeat: true
        property real last: 0
        onRunningChanged: last = Date.now()
        onTriggered: {
            const now = Date.now();
            const dt = Math.min(0.04, (now - last) / 1000);
            last = now;
            const ls = win.ledges();
            const keep = [];
            let flying = 0;
            for (const b of win.bits) {
                if (b.key) { keep.push(b); continue; }
                const it = slots.itemAt(b.i);
                if (!it) continue;
                b.age += dt;
                const drag = b.age < 0.9 ? 1.1 : 3.2;
                const y0 = b.y;
                b.vy += (b.fall * 3.2 - drag * b.vy) * dt;
                b.vx += (Math.sin(b.age * 2.6 + b.ph) * 120 - drag * b.vx) * dt;
                b.x += b.vx * dt;
                b.y += b.vy * dt;
                b.rot += b.spin * dt;
                if (b.y > win.height + 12) { it.visible = false; continue; }
                if (b.vy > 0) {
                    for (const l of ls) {
                        if (y0 > l.y || b.y <= l.y || Math.random() > l.p) continue;
                        if (!l.segs.some(s => b.x > s[0] + 6 && b.x < s[1] - 6)) continue;
                        b.key = l.key; b.dx = b.x - l.x; b.base = l.y;
                        b.lift = 0.8 + Math.random() * 1.8;
                        b.y = l.y - b.lift;
                        b.rot = (Math.random() - 0.5) * 36;
                        break;
                    }
                }
                it.width = b.w;
                // tumbling: seen edge-on now and then; lying: nearly flat
                it.height = b.key ? 3.5 : Math.max(1.5, b.h * Math.abs(Math.cos(b.age * 5 + b.ph)));
                win.put(b, it);
                it.visible = true;
                if (!b.key) flying++;
                keep.push(b);
            }
            win.bits = keep;
            if (!flying) stop();
        }
    }
    // the ledges changed: what lay on a gone / moved one falls
    function settle() {
        const by = {};
        for (const l of ledges()) by[l.key] = l;
        let freed = false;
        for (const b of bits) {
            if (!b.key) continue;
            const it = slots.itemAt(b.i);
            const l = by[b.key];
            const island = b.key[0] === "l";
            if (l && Math.abs(l.y - b.base) <= 3 && (island || Math.abs(l.x + b.dx - b.x) <= 3)) {
                b.x = l.x + b.dx;               // an island slides: they ride along
                if (it) {
                    put(b, it);
                    it.visible = l.segs.some(s => b.x > s[0] && b.x < s[1]);    // under a window: hidden
                }
                continue;
            }
            b.key = "";
            b.age = 1;
            b.vx = (Math.random() - 0.5) * 120;
            b.vy = -30 * Math.random();
            freed = true;
        }
        if (freed) stepper.start();
    }
    Connections {
        target: SeasonState
        function onCapListChanged() { win.settle(); }
        function onLedgeListChanged() { win.settle(); }
    }
    Connections {
        target: NewYearState
        function onStruck() { win.cannons(65); rain2.restart(); rain3.restart(); }
    }
    Timer { id: rain2; interval: 24000; onTriggered: win.rain(60) }
    Timer { id: rain3; interval: 60500; onTriggered: win.cannons(45) }
    // the shell started (or the preview) on the day without a show: a sprinkle
    Timer {
        interval: 2500
        running: NewYearState.confetti && NewYearState.phase === ""
        onTriggered: if (!win.bits.length) win.rain(90)
    }
}
