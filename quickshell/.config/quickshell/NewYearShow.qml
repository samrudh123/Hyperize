// New Year, one per screen: what plays OVER everything, click-through — the
// countdown, the midnight show, the letter, a rocket from a clicked clock, and the
// fireworks while idle. See NewYearState.qml. The surface is only mapped
// while one of them is up.
import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: win

    required property var modelData
    screen: modelData
    readonly property string mon: screen ? screen.name : ""
    readonly property string phase: NewYearState.phase
    readonly property bool idleUp: phase === "" && NewYearState.idleShow
                                   && (SeasonState.idleRaw || NewYearState.previewIdle)

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "qs-newyear-show"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    color: "transparent"
    mask: Region {}
    visible: phase !== "" || idleUp || scrim.opacity > 0.01 || stage.busy

    // seconds from midnight: negative = counting down
    property real t: 0
    readonly property bool inShow: phase === "show"
    readonly property bool finale: inShow && t > 59.5

    Rectangle {
        id: scrim
        anchors.fill: parent
        color: "#05060f"
        opacity: win.idleUp ? 0.86 : win.phase === "" ? 0 : win.phase === "letter" ? (win.t > NewYearState.showSecs + NewYearState.letterSecs - 1.6 ? 0 : 0.62)
               : win.finale ? 0.62 : 0.42
        Behavior on opacity { NumberAnimation { duration: win.idleUp ? 2500 : 700; easing.type: Easing.InOutSine } }
    }

    FireworksStage {
        id: stage
        anchors.fill: parent
        dark: scrim.opacity > 0.2
        slow: win.idleUp || (Idle.onBattery && win.phase === "")
    }

    // ── choreography ──────────────────────────────────────────────────────
    property real nextLaunch: 0
    property bool salvo: false
    property bool spelled: false
    // rockets start from the tops of the bottom bar's islands
    function fireOne(size) {
        const pills = SeasonState.ledgeList.filter(l => l.mon === mon);
        const p = pills.length ? pills[Math.floor(Math.random() * pills.length)] : null;
        const x0 = p ? p.x + 8 + Math.random() * Math.max(1, p.w - 16) : width * (0.1 + 0.8 * Math.random());
        const y0 = p ? p.y : height;
        const x1 = Math.max(120, Math.min(width - 120, x0 + (Math.random() - 0.5) * width * 0.4));
        stage.launch(x0, y0, x1, height * (0.14 + 0.38 * Math.random()), size);
    }
    onPhaseChanged: {
        if (phase === "letter") return;                     // the last sparks fall on
        salvo = spelled = false;
        nextLaunch = 0;
        if (phase === "") stage.clear();
        else t = (Date.now() - NewYearState.target) / 1000;
    }
    onIdleUpChanged: {
        nextLaunch = 0;
        idleT = 0;
        idleSpell = 14;
        if (!idleUp && phase === "") stage.clear();
    }
    Timer {
        interval: 33; repeat: true
        running: win.phase !== ""
        onTriggered: {
            win.t = (Date.now() - NewYearState.target) / 1000;
            const t = win.t;
            // the first five leave early: they burst ON the stroke
            if (!win.salvo && t > -stage.flight) {
                win.salvo = true;
                for (let i = 0; i < 6; i++) win.fireOne(1.25);
                win.nextLaunch = 0.4;
            }
            if (t < 0) return;
            if (!win.spelled && t > 60) {
                win.spelled = true;
                stage.spell(win.width / 2, win.height * 0.42, win.width * 0.62);
            }
            if (t < 58.5 && t > win.nextLaunch) {
                const barrage = t > 47;
                win.fireOne(barrage ? 1.2 : 1);
                if (Math.random() < (barrage ? 0.4 : 0.25)) win.fireOne(0.8);
                win.nextLaunch = t + (barrage ? 0.28 + Math.random() * 0.25 : 0.6 + Math.random() * 1.0);
            }
        }
    }
    // idle: calmer, the year now and then
    property real idleT: 0
    property real idleSpell: 14
    Timer {
        interval: 100; repeat: true; running: win.idleUp
        onTriggered: {
            win.idleT += 0.1;
            if (win.idleT > win.idleSpell) {
                win.idleSpell = win.idleT + 60;
                win.nextLaunch = win.idleT + 7;
                stage.spell(win.width / 2, win.height * 0.42, win.width * 0.55);
            } else if (win.idleT > win.nextLaunch) {
                win.fireOne(1.1);
                win.nextLaunch = win.idleT + 0.7 + Math.random() * 1.5;
            }
        }
    }
    Connections {
        target: NewYearState
        function onBurstAt(m, x, y) {
            if (m !== win.mon) return;
            stage.launch(x, y, x + (Math.random() - 0.5) * 260, y + 170 + Math.random() * 170, 0.8);
        }
        function onStruck() {
            const r = NewYearState.clockRect(win.mon);
            wave.at = r || Qt.rect(win.width - 100, 5, 70, 32);
            wave.restart();
        }
    }

    // ── the countdown ─────────────────────────────────────────────────────
    Item {
        id: count
        readonly property real remain: -win.t
        readonly property int n: Math.ceil(remain)
        readonly property real f: n - remain                // 0..1 through this second
        visible: win.phase === "countdown" && remain > 0 && remain <= 10
        anchors.centerIn: parent
        width: 460; height: 460
        Canvas {
            id: ring
            anchors.fill: parent
            property real f: count.f
            onFChanged: if (count.visible) requestPaint()
            onPaint: {
                const c = getContext("2d");
                c.clearRect(0, 0, width, height);
                c.lineWidth = 6;
                c.lineCap = "round";
                c.strokeStyle = "rgba(255,255,255,0.10)";
                c.beginPath(); c.arc(230, 230, 210, 0, 2 * Math.PI); c.stroke();
                c.strokeStyle = stage.gold;
                c.beginPath(); c.arc(230, 230, 210, -Math.PI / 2, -Math.PI / 2 + 2 * Math.PI * (1 - f)); c.stroke();
            }
        }
        Text {
            anchors.centerIn: parent
            text: Math.max(1, count.n)
            color: count.n <= 3 ? stage.gold : "#ffffff"
            font.family: Theme.font
            font.pixelSize: 250
            font.weight: Font.Bold
            scale: 1 + 0.55 * Math.pow(1 - Math.min(1, count.f * 3.5), 3)
            opacity: Math.min(1, count.f * 8) * (count.f > 0.82 ? (1 - count.f) / 0.18 : 1)
        }
    }

    // ── the greeting ──────────────────────────────────────────────────────
    Text {
        readonly property real k: !win.inShow ? 0
            : win.t < 8 ? Math.min(1, win.t / 0.7) * Math.min(1, (8 - win.t) / 1.5)
            : win.t > 61.5 ? Math.min(1, (win.t - 61.5) / 1.2) * Math.max(0, Math.min(1, (69.5 - win.t) / 1.5)) : 0
        visible: k > 0
        opacity: k
        anchors.horizontalCenter: parent.horizontalCenter
        y: win.height * (win.t > 30 ? 0.66 : 0.46)
        text: "Happy New Year"
        color: "#fff4d6"
        style: Text.Outline
        styleColor: Qt.rgba(0, 0, 0, 0.35)
        font.family: Theme.font
        font.pixelSize: win.t > 30 ? 54 : 84
        font.weight: Font.Bold
        font.letterSpacing: 4
    }

    NewYearLetter {
        anchors.fill: parent
        up: win.phase === "letter"
    }

    // ── midnight on the clock: a gold shimmer, a wave through the bar ─────
    Item {
        id: wave
        property rect at: Qt.rect(0, 0, 0, 0)
        property real k: 1                                  // 0..1
        function restart() { waveAnim.restart(); }
        readonly property real cx: at.x + at.width / 2
        readonly property real cy: at.y + at.height / 2
        anchors.fill: parent
        visible: k < 1
        NumberAnimation {
            id: waveAnim
            target: wave; property: "k"; from: 0; to: 1; duration: 2600
        }
        Item {                                              // inside the bar: strong
            width: parent.width
            height: 42
            clip: true
            Repeater {
                model: 3
                Rectangle {
                    required property int index
                    readonly property real q: Math.max(0, wave.k * 1.25 - index * 0.11)
                    readonly property real r: q * win.width
                    x: wave.cx - r; y: wave.cy - r
                    width: 2 * r; height: 2 * r; radius: r
                    color: "transparent"
                    border.width: 14 - 3 * index
                    border.color: stage.gold
                    opacity: Math.max(0, 0.75 - 0.15 * index) * Math.max(0, 1 - q * 0.9)
                }
            }
        }
        Rectangle {                                         // out over the desktop: faint
            readonly property real r: wave.k * win.width * 0.8
            x: wave.cx - r; y: wave.cy - r
            width: 2 * r; height: 2 * r; radius: r
            color: "transparent"
            border.width: 5
            border.color: stage.gold
            opacity: 0.35 * (1 - wave.k)
        }
        Rectangle {                                         // the shimmer on the pill
            x: wave.at.x; y: wave.at.y
            width: wave.at.width; height: wave.at.height
            radius: 8
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "#00ffffff" }
                GradientStop { position: Math.max(0.001, wave.s01 - 0.25); color: "#00ffffff" }
                GradientStop { position: Math.max(0.002, Math.min(0.998, wave.s01)); color: "#d0ffffff" }
                GradientStop { position: Math.min(0.999, wave.s01 + 0.25); color: "#00ffffff" }
                GradientStop { position: 1; color: "#00ffffff" }
            }
        }
        readonly property real s01: ((k * 3) % 1) * 1.0
    }
}
