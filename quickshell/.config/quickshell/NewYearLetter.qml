// New Year: the letter after the finale. An envelope drops in, its seal pops,
// the flap opens, the letter slides out, grows and writes itself; at the end
// everything fades. Placed by one clock, lt (seconds into the letter phase),
// so `newyear seek` can jump anywhere. The words: NewYearState.letterText.
import QtQuick
import QtQuick.Shapes

Item {
    id: root
    property bool up: false
    property real lt: 0
    visible: up
    opacity: 1 - seg(NewYearState.letterSecs - 1.6, NewYearState.letterSecs - 0.1)

    FrameAnimation {
        running: root.up
        onTriggered: root.lt = (Date.now() - NewYearState.target) / 1000 - NewYearState.showSecs
    }
    onUpChanged: lt = 0

    // 0..1 through [a, b] s, eased
    function seg(a, b) {
        const x = Math.max(0, Math.min(1, (lt - a) / (b - a)));
        return x * x * (3 - 2 * x);
    }
    function back(x) { return 1 + 2.4 * Math.pow(x - 1, 3) + 1.4 * Math.pow(x - 1, 2); }

    readonly property real drop: back(Math.max(0, Math.min(1, (lt - 0.6) / 0.9)))
    readonly property real sealK: seg(2.0, 2.45)
    readonly property real flapK: seg(2.4, 3.2)
    readonly property real slide: seg(3.2, 4.4)
    readonly property real grow: seg(4.5, 5.5)

    readonly property real ex: width / 2
    readonly property real ey: height * 0.6

    // ── the envelope: back + open flap │ letter │ pocket + closed flap + seal
    component Env: Item {
        width: 460; height: 290
        x: root.ex - 230
        y: root.ey - 145 - (1 - root.drop) * (root.ey + 200) + root.grow * root.height * 0.45
        opacity: 1 - root.grow
    }
    component Flap: Shape {
        id: flap
        width: 460; height: 175
        preferredRendererType: Shape.CurveRenderer
        property color fill
        transform: Scale { origin.y: 0; yScale: Math.cos(root.flapK * Math.PI) }
        ShapePath {
            fillColor: flap.fill
            strokeColor: "#b98d3e"; strokeWidth: 1.5
            joinStyle: ShapePath.RoundJoin
            startX: 2; startY: 1
            PathLine { x: 458; y: 1 }
            PathLine { x: 238; y: 168 }
            PathQuad { x: 222; y: 168; controlX: 230; controlY: 174 }
            PathLine { x: 2; y: 1 }
        }
    }
    Env {
        Rectangle { anchors.fill: parent; radius: 8; color: "#c9a765" }
        Flap { fill: "#d9bb7c"; visible: root.flapK > 0.5 }
    }

    Rectangle {
        id: paper
        readonly property real cy0: root.ey + 8 - (1 - root.drop) * (root.ey + 200)
        width: Math.min(720, root.width * 0.8)
        height: body.implicitHeight + sign.implicitHeight + 150
        scale: 0.56 + 0.44 * root.grow
        x: root.ex - width / 2
        y: cy0 - root.slide * 275 + root.grow * (root.height * 0.48 - (root.ey + 8 - 275)) - height / 2
        radius: 6
        color: "#fffaf0"
        Rectangle {
            anchors.fill: parent; anchors.margins: 14
            radius: 3; color: "transparent"
            border.width: 1.5; border.color: "#d8b25a"
        }
        Text {
            id: body
            readonly property var words: NewYearState.letterText.split(" ")
            x: 60; y: 58
            width: parent.width - 120
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            lineHeight: 1.25
            textFormat: Text.StyledText
            font.family: "IBM Plex Serif"
            font.italic: true
            font.pixelSize: 33
            color: "#3b2f2a"
            // word by word: the layout is whole from the start, only alpha moves
            text: words.map((w, i) => {
                const a = root.seg(5.4 + i * 0.2, 5.9 + i * 0.2);
                const hex = ("0" + Math.round(a * 255).toString(16)).slice(-2);
                return '<font color="#' + hex + (w === "" + NewYearState.year ? "b07a14" : "3b2f2a") + '">' + w + '</font>';
            }).join(" ")
        }
        Text {
            id: sign
            anchors { right: parent.right; rightMargin: 60; top: body.bottom; topMargin: 30 }
            text: NewYearState.letterFrom
            opacity: root.seg(9.3, 10.3)
            font.family: "IBM Plex Serif"
            font.italic: true
            font.weight: Font.DemiBold
            font.pixelSize: 29
            color: "#a8324a"
        }
    }

    Env {
        visible: opacity > 0
        Shape {                                             // the pocket
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: "#efd9a7"; strokeColor: "#b98d3e"; strokeWidth: 1.5
                joinStyle: ShapePath.RoundJoin
                startX: 1; startY: 4
                PathLine { x: 230; y: 170 }
                PathLine { x: 459; y: 4 }
                PathLine { x: 459; y: 282 }
                PathQuad { x: 452; y: 289; controlX: 459; controlY: 289 }
                PathLine { x: 8; y: 289 }
                PathQuad { x: 1; y: 282; controlX: 1; controlY: 289 }
                PathLine { x: 1; y: 4 }
            }
            ShapePath {                                     // its folds
                fillColor: "transparent"; strokeColor: "#80b98d3e"; strokeWidth: 1.5
                startX: 4; startY: 287
                PathLine { x: 190; y: 141 }
                PathMove { x: 456; y: 287 }
                PathLine { x: 270; y: 141 }
            }
        }
        Flap { fill: "#f6e4b8"; visible: root.flapK <= 0.5 }
        Rectangle {                                         // the seal
            x: 230 - 32; y: 160 - 32
            width: 64; height: 64; radius: 32
            color: "#a8324a"
            border.width: 3; border.color: "#8a2439"
            scale: 1 + 0.7 * root.sealK
            opacity: 1 - root.sealK
            Text {
                anchors.centerIn: parent
                text: "27"
                color: "#f6d9a0"
                font.family: "IBM Plex Serif"; font.weight: Font.Bold; font.pixelSize: 26
            }
        }
    }
}
