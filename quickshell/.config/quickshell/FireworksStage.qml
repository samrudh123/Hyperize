// A sky for fireworks (New Year: NewYearShow.qml). launch() sends a rocket up
// that bursts, spell() writes 2027 in sparks. A fixed pool of Firework items
// on one clock (`now`, seconds), which only runs while something burns.
import QtQuick

Item {
    id: stage

    property real now: 0
    property bool slow: false                 // ~30 fps (the idle show, battery)
    property bool dark: false                 // a dark scrim is behind it
    readonly property color gold: "#ffcf5c"
    property real busyUntil: 0
    readonly property bool busy: now < busyUntil

    // the theme's pastels, brightened: they are lights here
    function vivid(c) {
        return c.hsvSaturation < 0.08 ? c : Qt.hsva(c.hsvHue, Math.min(0.85, c.hsvSaturation * 1.5 + 0.08), 1, 1);
    }
    readonly property var colours: [gold, Theme.accent, Theme.pink, Theme.sky, Theme.green,
                                    Theme.peach, Theme.mauve, Theme.red, Theme.accent].map(vivid)
    function pick() { return colours[Math.floor(Math.random() * colours.length)]; }

    function free(rep) {
        for (let i = 0; i < rep.count; i++) {
            const it = rep.itemAt(i);
            if (it && !it.busy) return it;
        }
        return null;
    }
    function until(t) { if (t > busyUntil) busyUntil = t; }

    readonly property real flight: 1.1        // s a rocket takes
    // from (x0, y0) up to a burst at (x1, y1)
    function launch(x0, y0, x1, y1, size) {
        const r = free(rockets), b = free(bursts);
        if (!r || !b) return;
        const c = pick();
        r.fire({ born: now, life: flight, mode: 4, origin: Qt.point(x0, y0), target: Qt.point(x1, y1),
                 colA: gold, colB: c });
        burst(b, x1, y1, now + flight, size, c);
    }
    function burst(b, x, y, at, size, c) {
        const k = Math.random();
        const mode = k < 0.55 ? 0 : k < 0.75 ? 1 : 2;
        const life = mode === 2 ? 3.2 : 2.1;
        b.fire({ born: at, life: life, mode: mode, origin: Qt.point(x, y),
                 radius: (size || 1) * (150 + Math.random() * 110) * (mode === 2 ? 1.15 : 1),
                 colA: mode === 2 ? gold : c, colB: Math.random() < 0.5 ? c : pick() });
        until(at + life);
    }
    // the year: life 9.5 s, its last 3 falling and fading
    readonly property real spellLife: 9.5
    function spell(x, y, width) {
        year.fire({ born: now, life: spellLife, mode: 3, origin: Qt.point(x, y), radius: width / 4.84,
                    colA: gold, colB: Qt.lighter(gold, 1.25) });
        until(now + spellLife);
    }
    function clear() {
        for (const rep of [rockets, bursts])
            for (let i = 0; i < rep.count; i++) rep.itemAt(i).born = -1e9;
        year.born = -1e9;
        busyUntil = now;
    }

    FrameAnimation {
        running: stage.busy && !stage.slow && stage.visible
        onTriggered: stage.now += Math.min(0.05, frameTime)
    }
    Timer {
        interval: 33; repeat: true
        running: stage.busy && stage.slow && stage.visible
        property real last: 0
        onRunningChanged: last = Date.now()
        onTriggered: {
            const t = Date.now();
            stage.now += Math.min(0.1, (t - last) / 1000);
            last = t;
        }
    }

    Repeater { id: rockets; model: 12; delegate: Firework { sky: stage; sparks: 60 } }
    Repeater { id: bursts; model: 22; delegate: Firework { sky: stage; sparks: 120 } }
    Firework { id: year; sky: stage; sparks: 680 }
}
