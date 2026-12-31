// The accent clock pill. Click opens the calendar (CalendarPopup.qml:
// today, the month with task deadlines, the picked day's agenda);
// right-click toggles time / date (waybar's format-alt); scrolling over the
// clock pages the open calendar by month. (Was a hover card, CalendarCard.qml
// — kept, unused.)
import QtQuick
import Quickshell
import Quickshell.Io

Pill {
    id: clock

    property bool showDate: false

    SystemClock {
        id: sys
        precision: SystemClock.Minutes
    }

    label: showDate ? "\u{f00ed} " + Qt.formatDate(sys.date, "ddd dd MMM")
                    : "\u{f0954} " + Qt.formatTime(sys.date, "HH:mm")
    fg: Theme.crust
    bg: gold ? "#ffcf5c" : Theme.accent
    hoverBg: Qt.lighter(bg, 1.08)
    fontWeight: Font.Bold
    tip: Qt.formatDate(sys.date, "dddd d MMMM yyyy")
         + PillClicks.hintLine("clock")

    pillId: "clock"                    // wheel: Settings › Pills
    onClicked: button => {
        NewYearState.clockClicked(clock);          // Jan 1: also a rocket
        PillClicks.dispatch("clock", button, {
        calendar: () => cal.toggle(),
        date: () => { showDate = !showDate; },
        tasks: () => Quickshell.execDetached(["/usr/bin/python3", Theme.hypr + "/tasks.py", "toggle"])
        });
    }
    // scroll: Settings › Pills (default: page the calendar while it is open)
    scrollTable: ({ month: dir => { if (cal.isOpen) cal.page(-dir); } })

    // New Year: the pill flips over at midnight and turns gold for the show
    readonly property var barWindow: QsWindow.window
    readonly property bool gold: NewYearState.phase === "show"
    transform: Rotation {
        id: flip
        origin.x: clock.width / 2
        origin.y: clock.height / 2
        axis { x: 1; y: 0; z: 0 }
    }
    NumberAnimation {
        id: flipAnim
        target: flip; property: "angle"; from: 0; to: 360
        duration: 1100; easing.type: Easing.InOutCubic
    }
    Connections {
        target: NewYearState
        function onStruck() { flipAnim.restart(); }
    }
    Component.onCompleted: NewYearState.addClock(clock)
    Component.onDestruction: NewYearState.removeClock(clock)

    CalendarPopup {
        id: cal
        pill: clock
    }

    // keybind / testing hook, on the focused screen's bar only
    readonly property bool onActiveScreen: !!cal.anchor.window && !!cal.anchor.window.screen
                                           && cal.anchor.window.screen.name === BarState.active
    IpcHandler {
        target: "calendar"
        enabled: clock.onActiveScreen
        function toggle(): void { cal.toggle(); }
        function open(): void { cal.open(); }
        function close(): void { cal.close(); }
    }
}
