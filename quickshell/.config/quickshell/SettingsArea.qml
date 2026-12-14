// SettingsField over several lines: the same dim box, accent border while
// focused, placeholder and keys (Enter emits `accepted`, Esc `escaped`,
// ↑ / ↓ on to the panel's other controls — from the first / last line, else
// they move the caret), plus Shift+Enter for a new line. Long lines wrap; the
// box grows with the text up to maxLines, then scrolls.
//
//     SettingsArea { placeholder: "Task"; minHeight: 36; onAccepted: save(text) }
import QtQuick

Rectangle {
    id: f

    property alias text: input.text
    property string placeholder
    property int minHeight: 34
    property int maxLines: 8
    readonly property alias input: input

    signal edited(string text)
    signal accepted()
    signal escaped()

    readonly property int vpad: 9
    implicitWidth: 240
    implicitHeight: Math.max(minHeight, flick.height + 2 * vpad)
    radius: 9
    color: Theme.alpha(Theme.surface0, 0.8)
    border.width: 1
    border.color: input.activeFocus ? Theme.alpha(Theme.tintOf(parent), 0.8) : Theme.alpha(Theme.surface1, 0.8)
    Behavior on border.color { ColorAnimation { duration: Theme.fast } }

    FontMetrics { id: fm; font: input.font }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.IBeamCursor
        onClicked: { input.forceActiveFocus(); input.cursorPosition = input.length; }
    }

    Flickable {
        id: flick
        anchors { left: parent.left; right: parent.right; leftMargin: 11; rightMargin: 11; verticalCenter: parent.verticalCenter }
        height: Math.min(input.contentHeight, Math.ceil(fm.lineSpacing * f.maxLines))
        contentWidth: width
        contentHeight: input.contentHeight
        clip: true
        interactive: contentHeight > height
        boundsBehavior: Flickable.StopAtBounds
        // keep the caret in view while typing past maxLines
        function follow(r) {
            if (contentY > r.y) contentY = r.y;
            else if (contentY + height < r.y + r.height) contentY = r.y + r.height - height;
        }

        TextEdit {
            id: input
            width: flick.width
            textFormat: TextEdit.PlainText
            wrapMode: TextEdit.Wrap
            color: Theme.text
            selectionColor: Theme.alpha(Theme.tintOf(f), 0.4)
            selectByMouse: true
            activeFocusOnTab: f.visible
            font.family: Theme.font
            font.pixelSize: 12
            onTextChanged: f.edited(text)
            onCursorRectangleChanged: flick.follow(cursorRectangle)
            // see BarState.typing: in a bar popup the keys arrive at a bar
            onFocusChanged: if (focus) BarState.typing = input
            cursorVisible: activeFocus || (focus && BarState.typing === input)

            function panelOf() {
                for (let x = f.parent; x; x = x.parent) if (x.panelPopup !== undefined) return x.panelPopup;
                return null;
            }
            // ↑ / ↓ in a bar panel: on to the section's other controls (as
            // SettingsField), but only from the first / last line
            function step(ev, d) {
                const r = cursorRectangle;
                const edge = d < 0 ? r.y < fm.lineSpacing / 2 : r.y + r.height > contentHeight - fm.lineSpacing / 2;
                const p = (ev.modifiers & Qt.ControlModifier) || !edge ? null : panelOf();
                if (!p) { ev.accepted = false; return; }
                ev.accepted = true;
                BarState.kbItem = input;
                p.moveInSection(d);
            }
            function newline() {
                if (selectionStart !== selectionEnd) remove(selectionStart, selectionEnd);
                insert(cursorPosition, "\n");
            }
            Keys.onPressed: ev => {
                if (ev.key === Qt.Key_Escape) { ev.accepted = true; focus = false; f.escaped(); }
                else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) {
                    ev.accepted = true;
                    if (ev.modifiers & Qt.ShiftModifier) newline(); else f.accepted();
                }
                else if (ev.key === Qt.Key_Up) step(ev, -1);
                else if (ev.key === Qt.Key_Down) step(ev, 1);
                // a TextEdit would type a tab: Tab moves on, like in a SettingsField
                else if (ev.key === Qt.Key_Tab || ev.key === Qt.Key_Backtab) {
                    ev.accepted = true;
                    const back = ev.key === Qt.Key_Backtab || (ev.modifiers & Qt.ShiftModifier);
                    const p = panelOf();
                    if (p) p.navKey(back ? Qt.Key_Backtab : Qt.Key_Tab, 0);
                    else { const n = nextItemInFocusChain(!back); if (n) n.forceActiveFocus(); }
                }
            }

            Text {
                visible: !input.text
                width: parent.width
                elide: Text.ElideRight
                text: f.placeholder
                color: Theme.overlay0
                font: input.font
            }
        }
    }
}
