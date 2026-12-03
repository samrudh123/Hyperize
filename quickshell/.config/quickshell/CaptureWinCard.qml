// A window card for the capture panel's window picker (RecordPopup.qml):
// the window's live picture (toplevel capture, only while its workspace is
// on screen — a hidden one would come back blank), else its app icon; the
// title and the workspace below. Click / Enter picks it.
import QtQuick
import Quickshell
import Quickshell.Wayland

Rectangle {
    id: wc
    required property var modelData
    property var panel                        // the RecordPopup
    property Item grid                        // the Grid the cards sit in (width)
    property var flick                        // its Flickable (ensureVisible)
    readonly property var t: modelData
    readonly property var ipc: t.lastIpcObject || ({})
    readonly property bool live: panel.onScreen(t)
    // the same id the workspace pills and the dock use for their glyphs
    readonly property string cls: (t.wayland && t.wayland.appId) || ipc["class"] || ""
    readonly property var entry: {
        DesktopEntries.applications.values;          // re-run once they're loaded
        return cls ? DesktopEntries.heuristicLookup(cls) : null;
    }
    // the dock's themed glyph (in the theme's colours), else the app's own icon
    property bool themed: true
    onClsChanged: themed = true
    readonly property string iconSrc: themed
        ? "file://" + Theme.home + "/.local/share/nwg-dock-hyprland/mocha-icons/" + cls + ".svg?" + Theme.themeId
        : Quickshell.iconPath(entry && entry.icon ? entry.icon : cls.toLowerCase(), "application-x-executable")
    readonly property color tint: panel.pickTint
    readonly property color panelTint: tint       // its focus ring
    readonly property bool lit: wma.containsMouse || activeFocus || BarState.kbItem === wc
    activeFocusOnTab: visible
    onActiveFocusChanged: if (activeFocus) flick.ensureVisible(wc)
    function kbActivate() { panel.pickWindow(t); }
    Keys.onPressed: ev => {
        if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter || ev.key === Qt.Key_Space) { kbActivate(); ev.accepted = true; }
    }
    width: (grid.width - grid.spacing) / 2
    height: 146
    radius: 14
    color: lit ? Theme.alpha(tint, 0.2) : Theme.alpha(Theme.surface1, 0.45)
    border.width: 1
    border.color: Theme.alpha(tint, lit ? 0.6 : 0.15)
    Behavior on color { ColorAnimation { duration: Theme.fast } }
    scale: wma.pressed ? 0.96 : 1
    Behavior on scale { NumberAnimation { duration: 110 } }

    // the picture: the window itself, fitted; the app icon until a frame
    // comes (or for good, on a hidden workspace)
    Rectangle {
        id: frame
        x: 6
        y: 6
        width: parent.width - 12
        height: 100
        radius: 10
        color: Theme.alpha(Theme.crust, 0.55)
        clip: true
        readonly property var sz: wc.ipc.size || [16, 10]
        readonly property real k: Math.min((width - 8) / Math.max(1, sz[0]), (height - 8) / Math.max(1, sz[1]))
        ScreencopyView {
            id: grab
            anchors.centerIn: parent
            width: frame.sz[0] * frame.k
            height: frame.sz[1] * frame.k
            captureSource: panel.picking !== "" && wc.live ? wc.t.wayland : null
            live: true
            visible: wc.live && hasContent
        }
        Image {
            anchors.centerIn: parent
            visible: !grab.visible
            width: 40
            height: 40
            sourceSize: Qt.size(40, 40)
            source: wc.iconSrc
            onStatusChanged: if (status === Image.Error && wc.themed) wc.themed = false
        }
    }
    Item {
        x: 10
        y: 112
        width: parent.width - 20
        height: 24
        Image {
            id: smallIcon
            anchors.verticalCenter: parent.verticalCenter
            width: 16
            height: 16
            sourceSize: Qt.size(16, 16)
            source: wc.iconSrc
            onStatusChanged: if (status === Image.Error && wc.themed) wc.themed = false
        }
        Text {
            anchors.left: smallIcon.right
            anchors.leftMargin: 6
            anchors.right: wsBadge.left
            anchors.rightMargin: 6
            anchors.verticalCenter: parent.verticalCenter
            text: wc.t.title || wc.cls
            elide: Text.ElideRight
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: 11
            font.weight: Font.DemiBold
        }
        // its workspace
        Rectangle {
            id: wsBadge
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: wsText.implicitWidth + 12
            height: 18
            radius: 9
            color: Theme.alpha(wc.tint, wc.live ? 0.22 : 0.1)
            Text {
                id: wsText
                anchors.centerIn: parent
                text: wc.t.workspace ? wc.t.workspace.name || String(wc.t.workspace.id) : ""
                color: wc.live ? wc.tint : Theme.subtext0
                font.family: Theme.font
                font.pixelSize: 10
                font.weight: Font.Bold
            }
        }
    }
    MouseArea {
        id: wma
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: panel.pickWindow(wc.t)
    }
    FocusRing {}
}
