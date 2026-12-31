// New Year 2027 — on ANY theme, by the date alone: the countdown from
// 23:59:50 on Dec 31, the midnight show, and on Jan 1 gold lights, confetti,
// fireworks when idle and on a clock click. Gone at 00:00 on Jan 2.
//
//   NewYearShow.qml      countdown, fireworks, clock shimmer, idle show
//   NewYearLetter.qml    the envelope + letter after the finale
//   NewYearOverlay.qml   gold lights under the top bar, confetti
//   FireworksStage.qml / Firework.qml / shaders/firework.*
//   ~/.zshrc fortunefetch: the terminal greeting on that day
//
// The show waits (and plays later that day) while the screen is locked or
// off, a window is fullscreen, or battery-saver is on; it plays once
// (~/.local/state/newyear/shown-2027). On low battery only still lights stay.
// Off: Settings › Appearance › New Year (season-fx.json "newyear": false).
//
//   qs ipc call newyear preview     the countdown + show + letter now, then 20 s of the day
//   qs ipc call newyear day on|off  the Jan 1 look, without the show
//   qs ipc call newyear idle        12 s of the idle show
//   qs ipc call newyear stop        end a show / previews
//   qs ipc call newyear seek S      jump: S s left of the countdown / into the show
//                                   (from showSecs on: the letter)
//   qs ipc call newyear testat S D  pretend midnight is in S s and the day
//                                   lasts D s (until qs restarts)
//
// SeasonState reads this; this must NOT read SeasonState (a singleton cycle).
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property int year: 2027
    property real t0: new Date(year, 0, 1).getTime()
    property real t1: new Date(year, 0, 2).getTime()
    property string marker: "shown-" + year
    readonly property string stateDir: Quickshell.env("XDG_STATE_HOME") || Theme.home + "/.local/state"

    readonly property bool enabled: {
        try { return JSON.parse(fxFile.text() || "{}").newyear !== false; } catch (e) { return true; }
    }
    FileView {
        id: fxFile
        path: Theme.hypr + "/theme/season-fx.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
    }
    property bool saver: false
    FileView {
        id: saverFile
        path: root.stateDir + "/battery-saver/low"
        printErrors: false
        onLoaded: root.saver = true
        onLoadFailed: root.saver = false
    }

    // ── what is on ────────────────────────────────────────────────────────
    property bool isDay: false                // Jan 1, by the clock
    property bool previewDay: false
    readonly property bool festive: enabled && (isDay || previewDay)
    readonly property bool lights: festive
    readonly property bool confetti: festive && !saver
    readonly property bool idleShow: festive && !saver
    property bool previewIdle: false

    property string phase: ""                 // "" | "countdown" | "show" | "letter"
    property bool previewing: false
    property real target: 0                   // when the countdown hits zero (ms)
    readonly property int showSecs: 71
    readonly property int letterSecs: 28
    readonly property string letterText: "May you have a beautiful, exciting and limit-breaking 2027 filled with a colorful mix of various experiences."
    readonly property string letterFrom: "- Love From Samrudh"
    // the surfaces exist while there's something to draw (+ a fade out)
    readonly property bool wanted: festive || phase !== ""
    property bool present: false
    onWantedChanged: if (wanted) { goneTimer.stop(); present = true; } else goneTimer.restart()
    Timer { id: goneTimer; interval: 2500; onTriggered: root.present = false }

    signal struck()                           // zero: the show starts
    signal burstAt(string mon, real x, real y)

    function countdown(at) {
        target = at;
        phase = "countdown";
        zero.interval = Math.max(1, at - Date.now());
        zero.restart();
    }
    Timer { id: zero; onTriggered: root.startShow() }
    function startShow() {
        zero.stop();
        target = Date.now();
        phase = "show";
        if (previewing) previewDay = true;
        else mark.running = true;
        showEnd.interval = showSecs * 1000;
        showEnd.restart();
        tick();
        struck();
        console.info("newyear: show", previewing ? "(preview)" : "");
    }
    Timer { id: showEnd; onTriggered: root.phase === "show" ? root.startLetter() : root.endShow() }
    // target stays: the letter is the show's clock from showSecs on
    function startLetter() {
        phase = "letter";
        showEnd.interval = Math.max(1, target + (showSecs + letterSecs) * 1000 - Date.now());
        showEnd.restart();
    }
    function endShow() {
        phase = "";
        if (previewing) { previewing = false; previewEnd.restart(); }
    }
    Timer { id: previewEnd; interval: 20000; onTriggered: root.previewDay = false }
    Process {
        id: mark
        command: ["sh", "-c", 'mkdir -p "$1/newyear" && touch "$1/newyear/$2"', "sh", root.stateDir, root.marker]
    }
    function preview() {
        stop();
        previewing = true;
        countdown(Date.now() + 10400);
    }
    function stop() {
        zero.stop(); showEnd.stop(); previewEnd.stop();
        phase = "";
        previewing = previewDay = previewIdle = false;
    }
    onEnabledChanged: { if (!enabled) stop(); tick(); }

    // ── the clock ─────────────────────────────────────────────────────────
    // Timers stand still during suspend, so near the day it looks at the real
    // time every 30 s; far from it hourly; after it never.
    property bool shown: false
    property bool probed: false
    Timer { id: ticker; onTriggered: root.tick() }
    function tick() {
        ticker.stop();
        const now = Date.now();
        isDay = now >= t0 && now < t1;
        if (now >= t1) return;
        const lead = t0 - now;
        let next = 30000;
        if (lead > 36 * 3600e3) next = 3600e3;
        else if (lead > 12000) next = Math.min(30000, lead - 11500);
        else if (lead > 0) next = lead + 20;
        else next = Math.min(shown || !enabled ? 30000 : 5000, t1 - now + 20);
        if (lead < 60000) saverFile.reload();
        // a try: at 23:59:48 for the countdown, then until it has been shown
        if (enabled && !shown && phase === "" && lead <= 12000) probe.running = true;
        ticker.interval = Math.max(20, next);
        ticker.start();
    }
    // may the show play now? prints one word, or the monitors + clients
    Process {
        id: probe
        command: ["sh", "-c",
            '[ -e "$1/newyear/$2" ] && { echo shown; exit; }; pidof hyprlock >/dev/null && { echo locked; exit; }; '
            + '[ -e "$1/battery-saver/low" ] && { echo saver; exit; }; '
            + 'printf "{\\"m\\":"; hyprctl monitors -j; printf ",\\"c\\":"; hyprctl clients -j; echo "}"',
            "sh", root.stateDir, root.marker]
        stdout: StdioCollector { onStreamFinished: root.probeDone(text.trim()) }
    }
    property string waitingFor: ""
    function probeDone(s) {
        let why = "";
        if (s === "shown") { shown = true; why = s; }
        else if (s[0] !== "{") why = s || "no answer";
        else {
            try {
                const o = JSON.parse(s);
                const act = {};
                for (const m of o.m) act[m.activeWorkspace.id] = true;
                if (!o.m.some(m => m.dpmsStatus)) why = "screen off";
                else if (o.c.some(c => c.fullscreen >= 2 && c.mapped && !c.hidden && act[c.workspace.id])) why = "fullscreen";
            } catch (e) { why = "bad answer"; }
        }
        if (why !== waitingFor) console.info("newyear: waiting for", why || "nothing");
        waitingFor = why;
        if (why || !enabled || shown || phase !== "") return;
        const now = Date.now();
        if (now >= t1) return;
        shown = true;
        if (now < t0) countdown(t0);
        else startShow();
    }
    Component.onCompleted: tick()

    // ── the clock pills (Clock.qml), for the shimmer and the shockwave ────
    property var clocks: []
    function addClock(c) { clocks = clocks.concat([c]); }
    function removeClock(c) { clocks = clocks.filter(x => x !== c); }
    function clockRect(mon) {
        for (const c of clocks) {
            const w = c.barWindow;
            if (!w || !w.screen || w.screen.name !== mon) continue;
            const p = c.mapToItem(null, 0, 0);
            return Qt.rect(p.x + 1, p.y, c.width - 2, c.height);
        }
        return null;
    }
    function clockClicked(c) {
        const w = c.barWindow;
        if (!festive || saver || !w || !w.screen) return;
        const p = c.mapToItem(null, c.width / 2, c.height);
        burstAt(w.screen.name, p.x, p.y);
    }

    IpcHandler {
        target: "newyear"
        function preview(): void { root.preview(); }
        function day(on: string): void { root.previewDay = on !== "off"; }
        function idle(): void { root.previewDay = true; root.previewIdle = true; idleEnd.restart(); }
        function burst(): void { if (root.clocks.length) root.clockClicked(root.clocks[0]); }
        function stop(): void { root.stop(); }
        function seek(s: int): void {
            if (root.phase === "countdown") root.countdown(Date.now() + s * 1000);
            else if (root.phase !== "") {
                root.target = Date.now() - s * 1000;
                if (s >= root.showSecs) { root.startLetter(); return; }
                root.phase = "show";
                showEnd.interval = Math.max(1, (root.showSecs - s) * 1000);
                showEnd.restart();
            }
        }
        function testat(s: int, d: int): void {
            root.stop();
            root.marker = "test-" + Date.now();
            root.shown = false;
            root.t0 = Date.now() + s * 1000;
            root.t1 = root.t0 + d * 1000;
            root.tick();
        }
        function state(): string {
            return JSON.stringify({ enabled: root.enabled, isDay: root.isDay, previewDay: root.previewDay,
                                    phase: root.phase, shown: root.shown, waitingFor: root.waitingFor,
                                    saver: root.saver, present: root.present, nextTickMs: ticker.running ? ticker.interval : 0,
                                    from: new Date(root.t0).toString(), to: new Date(root.t1).toString() });
        }
    }
    Timer { id: idleEnd; interval: 12000; onTriggered: { root.previewIdle = false; root.previewDay = false; } }
}
