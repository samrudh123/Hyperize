// One firework of FireworksStage's pool: fills the stage, everything is drawn
// by shaders/firework.vert from `age`. fire() sets it off at `born` on the
// stage's clock (in the future = it waits).
import QtQuick

ShaderEffect {
    id: fw

    required property var sky
    property int sparks: 110
    property real born: -1e9

    property real life: 1
    property real mode: 0
    property real count: sparks
    property real radius: 200
    property real seed: 0
    property real solid: Theme.light && !sky.dark ? 0.9 : 0
    property point origin: Qt.point(0, 0)
    property point target: Qt.point(0, 0)
    property color colA: "#ffffff"
    property color colB: "#ffffff"
    readonly property real age: Math.max(0, sky.now - born)

    readonly property bool busy: sky.now < born + life
    anchors.fill: parent
    visible: sky.now >= born && busy
    blending: true
    mesh: GridMesh { resolution: Qt.size(1, 2 * fw.sparks - 1) }
    vertexShader: Qt.resolvedUrl("shaders/firework.vert.qsb")
    fragmentShader: Qt.resolvedUrl("shaders/firework.frag.qsb")

    function fire(o) {
        for (const k in o) fw[k] = o[k];
        seed = Math.random() * 90;
    }
}
