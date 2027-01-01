// Settings — a Serpantinum-style settings panel: a big centred card over the
// screen (no dim), tabs down the left (with a search that filters tabs and
// rows), the tab's page on the right.
//
//   open:   top bar ⚙ pill · `qs ipc call settings toggle|open TAB` (TAB "" = the last one; the arg is required) ·
//           BarState.panelRequested("settings", TAB)
//   close:  Esc · click outside the card · ⚙ again
//
// TAB = keybinds pills display appearance sound network kdeconnect tailscale
//       notifications power terminal about. Each page is its own Settings<Tab>.qml,
//       loaded only while shown (nothing runs while the panel is closed).
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland

Scope {
    id: root

    property bool isOpen: false
    property bool shown: false              // stays true through the closing fade
    // BarState keeps an open bar panel waiting (not closed) while this is up —
    // `shown`, not isOpen: when the layer unmaps after the fade, Hyprland
    // moves the keyboard again, so the panel takes it back only after that
    onShownChanged: BarState.settingsShown = shown

    // A bar panel opened while Settings is up (a pill clicked — the bars stay
    // outside Settings' layer, ExclusionMode.Normal) sits in front of it:
    // Settings lets go of the keyboard (OnDemand) so the panel has it and Esc
    // closes the panel first; once it closes, Settings takes it back. A panel
    // that was open BEFORE Settings opened waits behind it instead (BarState).
    property var popupOver: null
    onIsOpenChanged: popupOver = null
    Connections {
        target: BarState
        function onActivePopupChanged() {
            const p = BarState.activePopup;
            root.popupOver = root.isOpen && p && p.isOpen ? p : null;
        }
    }
    onPopupOverChanged: if (popupOver) retake.restart()
    Timer {
        id: retake
        interval: 60                         // Settings' OnDemand has been committed
        onTriggered: BarState.retake(root.popupOver)
    }
    property string tab: "keybinds"

    readonly property var tabs: [
        { id: "keybinds",      name: "Keybindings",   icon: "\u{f030c}", keys: "keyboard shortcuts hyprland neovim nvim vim binds hotkeys key combo workspace window focus move resize screenshot terminal browser launcher leader" },
        { id: "pills",         name: "Pills",         icon: "\u{f037d}", keys: "pills pill bar click right-click middle-click mouse buttons left right middle top bottom panel action" },
        { id: "display",       name: "Display",       icon: "\u{f0379}", keys: "monitor screen resolution refresh scale brightness night light kelvin mirror extend duplicate external bar bottom bar islands classic dock" },
        { id: "appearance",    name: "Appearance",    icon: "\u{f03d8}", keys: "theme accent colour color wallpaper lock screen font typeface look transparency opacity blur glass top bar workspaces season winter timers snow timers melt brush wipe brush new year 2027 fireworks confetti" },
        { id: "sound",         name: "Sound",         icon: "\u{f057e}", keys: "audio volume output input speaker microphone mic headphones mute mixer pavucontrol" },
        { id: "network",       name: "Network",       icon: "\u{f05a9}", keys: "wifi wi-fi bluetooth internet wireless ethernet wired ip address devices pair blueman location gps geolocation" },
        { id: "kdeconnect",    name: "KDE Connect",   icon: "\u{f011c}", keys: "phone android ring ping send files clipboard" },
        { id: "tailscale",     name: "Tailscale",     icon: "\u{f0317}", keys: "vpn tailnet ssh peers machines" },
        { id: "notifications", name: "Notifications", icon: "\u{f009a}", keys: "do not disturb dnd mako alerts popups history phone notifications" },
        { id: "power",         name: "Power",         icon: "\u{f0425}", keys: "battery charge profile performance saver balanced keep awake caffeine idle lock suspend sleep shutdown power off restart reboot logout" },
        { id: "terminal",      name: "Terminal",      icon: "\u{f018d}", keys: "terminal greeting fastfetch neofetch logo ubuntu cowsay cow fortune quotes quote jokes proverbs movies facts philosophy inspiration shell zsh ghostty details modules" },
        { id: "about",         name: "About",         icon: "\u{f02fd}", keys: "system version kernel host info os cpu processor memory ram disk storage gpu graphics" }
    ]

    function open(t) {
        if (t && tabs.some(x => x.id === t)) tab = t;
        hideTimer.stop();
        shown = true;
        isOpen = true;
    }
    function close() {
        if (!isOpen) return;
        isOpen = false;
        hideTimer.restart();
    }
    function toggle(t) {
        if (isOpen && (!t || t === tab)) close();
        else open(t);
    }

    Timer { id: hideTimer; interval: 220; onTriggered: { root.shown = false; SettingsState.query = ""; SettingsState.auth = null; } }

    Connections {
        target: BarState
        function onPanelRequested(name, arg) {
            if (name === "settings") root.toggle(arg);
            // another panel opens in front of Settings (popupOver below)
        }
    }
    Connections {
        target: SettingsState
        function onCloseRequested() { root.close(); }
    }

    // SUPER+I (hyprland.conf: `global, quickshell:settings`): straight in,
    // without starting a `qs ipc call` process first (~50 ms)
    GlobalShortcut {
        appid: "quickshell"
        name: "settings"
        description: "Open / close Settings"
        onPressed: root.toggle("")
    }

    IpcHandler {
        target: "settings"
        function toggle(tab: string): void { root.toggle(tab); }
        function open(tab: string): void { root.open(tab); }
        function close(): void { root.close(); }
        // open with the search filled in (also handy for testing)
        function search(text: string): void { root.open(""); SettingsState.query = text; }
    }

    LazyLoader {
        active: root.shown

        PanelWindow {
            id: win

            // Opening animates here, from the very first frame: the window
            // is created with root.isOpen already true, so the card's
            // Behaviors had nothing to animate and only Hyprland's layer fade
            // (now off for qs-settings) brought it in. `up` flips once the
            // window's first frames are out, so the card eases in.
            property bool up: false
            readonly property bool showing: root.isOpen && up
            readonly property real createdAt: Date.now()
            // flip after the first frames are out: the card starts at a
            // near-invisible opacity (not 0, which Qt skips drawing), so that
            // costly first draw (~80 ms) happens before the fade, not in it
            FrameAnimation {
                running: !win.up && win.backingWindowVisible
                property int n: 0
                onTriggered: if (++n >= 2) win.up = true
            }

            screen: Quickshell.screens.find(s => s.name === BarState.active) || Quickshell.screens[0]
            anchors { top: true; bottom: true; left: true; right: true }
            // between the bars, not over them: their pills stay clickable
            exclusionMode: ExclusionMode.Normal
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "qs-settings"
            WlrLayershell.keyboardFocus: !root.isOpen ? WlrKeyboardFocus.None
                                       : root.popupOver ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.Exclusive
            color: "transparent"

            // click outside closes (no dim: the screen behind stays as it is)
            MouseArea {
                anchors.fill: parent
                onClicked: root.close()
            }

            // ── winter (SeasonState) ────────────────────────────────────
            // Snow settles on the card's top edge while Settings is open and
            // falls off (WinterOverlay's clumps) when it closes; frost grows
            // in its corners (below). Not winter: none of this shows.
            property real snowT0: 0
            readonly property int snowMax: 14
            readonly property real snowGrow: SeasonState.settleSecs * 300
            function snowDepth(nowMs) {
                return snowT0 ? snowMax * Math.min(1, 0.08 + (nowMs - snowT0) / snowGrow) : 0;
            }
            Component.onCompleted: if (root.isOpen && SeasonState.capsOn) snowT0 = Date.now()
            Connections {
                target: root
                function onIsOpenChanged() {
                    if (root.isOpen) {
                        win.snowT0 = SeasonState.capsOn ? Date.now() : 0;
                        return;
                    }
                    const d = win.snowDepth(Date.now());
                    win.snowT0 = 0;
                    if (!SeasonState.capsOn || !win.screen || d < 0.6) return;
                    // the window sits between the bars (exclusionMode Normal)
                    const y0 = BarState.topShown ? (Theme.islands ? 42 : 40) : 0;
                    SeasonState.drop(win.screen.name, card.x + 12, y0 + card.y, card.width - 24, d);
                }
            }
            SnowCap {
                // follows the card's open / close scale (about its centre)
                readonly property real k: card.scale
                visible: SeasonState.capsOn && root.isOpen && win.snowT0 > 0 && depth > 0.3
                x: card.x + card.width * (1 - k) / 2 + 12 * k
                width: (card.width - 24) * k
                y: card.y + card.height * (1 - k) / 2 + base - height
                maxDepth: win.snowMax
                depth: win.snowDepth(SeasonState.now)
                seed: 41
                taperL: 22
                taperR: 22
                opacity: card.opacity
            }

            Rectangle {
                id: card
                width: Math.min(1120, parent.width - 80)
                height: Math.min(740, parent.height - 100)
                anchors.centerIn: parent
                radius: 20
                color: Theme.panel(Theme.base)
                border.width: 1
                border.color: Theme.alpha(Theme.surface1, 0.9)
                clip: true

                opacity: win.showing ? 1 : win.up ? 0 : 0.004
                scale: win.showing ? 1 : 0.96
                Behavior on opacity { NumberAnimation { duration: win.showing ? 170 : 150; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: win.showing ? 260 : 150; easing.type: win.showing ? Easing.OutBack : Easing.InCubic; easing.overshoot: 0.7 } }

                // swallow clicks so they don't reach the click-outside area
                MouseArea { anchors.fill: parent }

                // winter: frost feathers in the corners (over the content but
                // faint, and only near the corners; never takes input)
                ShaderEffect {
                    anchors.fill: parent
                    z: 100
                    visible: SeasonState.frostOn
                    blending: true
                    fragmentShader: Qt.resolvedUrl("shaders/frost.frag.qsb")
                    property size itemSize: Qt.size(width, height)
                    property real seed: 23
                    property real strength: Theme.light ? 0.75 : 0.6
                    property real radius: card.radius
                    property color frostColor: Theme.light ? "#9fb6d6" : "#dce9ff"
                }

                focus: true
                Component.onCompleted: forceActiveFocus()
                Keys.onPressed: ev => {
                    if (ev.key === Qt.Key_Escape) { root.close(); ev.accepted = true; }
                    else if ((ev.modifiers & Qt.ControlModifier) && ev.key === Qt.Key_F) { search.forceActiveFocus(); ev.accepted = true; }
                    else if ((ev.modifiers & Qt.ControlModifier) && (ev.key === Qt.Key_Tab || ev.key === Qt.Key_Backtab)) {
                        const vis = sidebar.visibleTabs;
                        const i = vis.findIndex(t => t.id === root.tab);
                        const d = ev.key === Qt.Key_Backtab || (ev.modifiers & Qt.ShiftModifier) ? -1 : 1;
                        if (vis.length) root.tab = vis[(i + d + vis.length) % vis.length].id;
                        ev.accepted = true;
                    }
                    // arrows etc. a focused control didn't take scroll the page
                    else if (!(ev.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) && pageLoader.item
                             && typeof pageLoader.item.scrollBy === "function") {
                        const pg = pageLoader.item;
                        const k = ev.key;
                        if (k === Qt.Key_Down) pg.scrollBy(pg.keyStep);
                        else if (k === Qt.Key_Up) pg.scrollBy(-pg.keyStep);
                        else if (k === Qt.Key_PageDown) pg.scrollBy(pg.height * 0.85);
                        else if (k === Qt.Key_PageUp) pg.scrollBy(-pg.height * 0.85);
                        else if (k === Qt.Key_Home) pg.scrollTo(0);
                        else if (k === Qt.Key_End) pg.scrollTo(pg.contentHeight);
                        else return;
                        ev.accepted = true;
                    }
                }
                // Tab onto a control below / above the fold scrolls it into view
                readonly property Item winFocus: Window.activeFocusItem
                onWinFocusChanged: {
                    const pg = pageLoader.item;
                    if (!winFocus || !pg || typeof pg.reveal !== "function") return;
                    for (let x = winFocus.parent; x; x = x.parent)
                        if (x === pg) { pg.reveal(winFocus); return; }
                }

                // ── sidebar ─────────────────────────────────────────────
                Rectangle {
                    id: sidebar
                    width: 270
                    height: parent.height
                    color: "transparent"

                    readonly property var visibleTabs: {
                        const q = SettingsState.query.trim().toLowerCase();
                        if (!q) return root.tabs;
                        const hit = root.tabs.filter(t => (t.name + " " + t.keys).toLowerCase().includes(q));
                        // no tab mentions it: keep them all (the page's rows still filter)
                        return hit.length ? hit : root.tabs;
                    }
                    onVisibleTabsChanged: {
                        if (visibleTabs.length && !visibleTabs.some(t => t.id === root.tab))
                            root.tab = visibleTabs[0].id;
                    }

                    // the tint: rounded on the left only (a wider rectangle,
                    // clipped) — an overlapping square-off strip would show
                    // as a darker band once the panel is translucent
                    Item {
                        width: parent.width
                        height: parent.height
                        clip: true
                        Rectangle {
                            width: parent.width + card.radius
                            height: parent.height
                            radius: card.radius
                            color: Theme.alpha(Theme.mantle, Theme.panelOpacity > 0.999 ? 0.9 : 0.35)
                        }
                    }
                    Rectangle {
                        anchors.right: parent.right
                        width: 1
                        height: parent.height
                        color: Theme.alpha(Theme.surface1, 0.6)
                    }

                    Column {
                        x: 18
                        y: 22
                        width: parent.width - 36
                        spacing: 16

                        Row {
                            spacing: 10
                            Rectangle {
                                width: 36
                                height: 36
                                radius: 11
                                color: Theme.accent
                                anchors.verticalCenter: parent.verticalCenter
                                Text {
                                    anchors.centerIn: parent
                                    text: "\u{f0493}"
                                    color: Theme.crust
                                    font.family: Theme.font
                                    font.pixelSize: 19
                                }
                            }
                            Text {
                                text: "Settings"
                                anchors.verticalCenter: parent.verticalCenter
                                color: Theme.text
                                font.family: Theme.font
                                font.pixelSize: 21
                                font.weight: Font.Bold
                            }
                        }

                        // search
                        Rectangle {
                            width: parent.width
                            height: 38
                            radius: 11
                            color: Theme.alpha(Theme.surface0, 0.8)
                            border.width: search.activeFocus ? 1 : 0
                            border.color: Theme.alpha(Theme.accent, 0.7)

                            Text {
                                id: lens
                                x: 12
                                anchors.verticalCenter: parent.verticalCenter
                                text: "\u{f0349}"
                                color: search.activeFocus ? Theme.accent : Theme.overlay1
                                font.family: Theme.font
                                font.pixelSize: 15
                            }
                            TextInput {
                                id: search
                                anchors { left: lens.right; leftMargin: 9; right: clear.left; rightMargin: 6; verticalCenter: parent.verticalCenter }
                                color: Theme.text
                                selectionColor: Theme.alpha(Theme.accent, 0.4)
                                font.family: Theme.font
                                font.pixelSize: 13
                                clip: true
                                text: SettingsState.query
                                onTextChanged: if (SettingsState.query !== text) SettingsState.query = text
                                Keys.onEscapePressed: ev => {
                                    if (text) { text = ""; ev.accepted = true; }
                                    else { card.forceActiveFocus(); root.close(); }
                                }
                                Keys.onReturnPressed: card.forceActiveFocus()
                                Text {
                                    visible: !search.text
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Search settings"
                                    color: Theme.overlay0
                                    font: search.font
                                }
                            }
                            Text {
                                id: clear
                                visible: search.text !== ""
                                anchors.right: parent.right
                                anchors.rightMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                text: "\u{f0156}"
                                color: Theme.overlay1
                                font.family: Theme.font
                                font.pixelSize: 14
                                MouseArea {
                                    anchors.fill: parent
                                    anchors.margins: -4
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: search.text = ""
                                }
                            }
                        }

                        Column {
                            width: parent.width
                            spacing: 3

                            Repeater {
                                model: sidebar.visibleTabs
                                delegate: Rectangle {
                                    id: tabItem
                                    required property var modelData
                                    readonly property bool sel: modelData.id === root.tab
                                    width: parent.width
                                    height: 42
                                    radius: 12
                                    color: sel ? Theme.accent : tabMa.containsMouse ? Theme.alpha(Theme.surface0, 0.9) : "transparent"
                                    Behavior on color { ColorAnimation { duration: Theme.fast; easing.type: Easing.OutQuint } }

                                    Rectangle {
                                        x: 6
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 30
                                        height: 30
                                        radius: 9
                                        color: tabItem.sel ? Theme.alpha(Theme.crust, 0.18) : "transparent"
                                        Text {
                                            anchors.centerIn: parent
                                            text: tabItem.modelData.icon
                                            color: tabItem.sel ? Theme.crust : Theme.subtext0
                                            font.family: Theme.font
                                            font.pixelSize: 16
                                        }
                                    }
                                    Text {
                                        x: 46
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: tabItem.modelData.name
                                        color: tabItem.sel ? Theme.crust : tabMa.containsMouse ? Theme.text : Theme.subtext1
                                        font.family: Theme.font
                                        font.pixelSize: 13
                                        font.weight: tabItem.sel ? Font.Bold : Font.Medium
                                    }
                                    MouseArea {
                                        id: tabMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: { root.tab = tabItem.modelData.id; card.forceActiveFocus(); }
                                    }
                                }
                            }

                            Text {
                                visible: SettingsState.query !== "" && sidebar.visibleTabs.length === root.tabs.length
                                topPadding: 10
                                leftPadding: 8
                                width: parent.width
                                wrapMode: Text.Wrap
                                text: "No tab is about “" + SettingsState.query + "” — filtering this page's settings"
                                color: Theme.overlay0
                                font.family: Theme.font
                                font.pixelSize: 12
                            }
                        }
                    }

                    Text {
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 16
                        x: 22
                        text: "↑↓ PgUp PgDn scroll · Ctrl+F search\nCtrl+Tab next tab · Esc close"
                        lineHeight: 1.3
                        color: Theme.overlay0
                        font.family: Theme.font
                        font.pixelSize: 10
                    }
                }

                // ── page ────────────────────────────────────────────────
                Item {
                    id: pageArea
                    anchors { left: sidebar.right; right: parent.right; top: parent.top; bottom: parent.bottom }
                    clip: true

                    // components, not file names: Quickshell then knows the
                    // page files (hot reload follows them)
                    Component { id: pKeybinds; SettingsKeybinds {} }
                    Component { id: pPills; SettingsPills {} }
                    Component { id: pDisplay; SettingsDisplay {} }
                    Component { id: pAppearance; SettingsAppearance {} }
                    Component { id: pSound; SettingsSound {} }
                    Component { id: pNetwork; SettingsNetwork {} }
                    Component { id: pKdeConnect; SettingsKdeConnect {} }
                    Component { id: pTailscale; SettingsTailscale {} }
                    Component { id: pNotifications; SettingsNotifications {} }
                    Component { id: pPower; SettingsPower {} }
                    Component { id: pTerminal; SettingsTerminal {} }
                    Component { id: pAbout; SettingsAbout {} }
                    readonly property var pages: ({
                        keybinds: pKeybinds, pills: pPills, display: pDisplay, appearance: pAppearance, sound: pSound,
                        network: pNetwork, kdeconnect: pKdeConnect, tailscale: pTailscale,
                        notifications: pNotifications, power: pPower, terminal: pTerminal, about: pAbout
                    })

                    Loader {
                        id: pageLoader
                        width: parent.width
                        height: parent.height
                        sourceComponent: pageArea.pages[root.tab] || null
                        onLoaded: {
                            // the page opening with the panel rides the card's
                            // own fade; a later one (tab switch, a slow page)
                            // slides in
                            if (Date.now() - win.createdAt < 60) { enter.stop(); opacity = 1; y = 0; }
                            else enter.restart();
                        }
                    }

                    // the new page slides up and fades in
                    ParallelAnimation {
                        id: enter
                        NumberAnimation { target: pageLoader; property: "opacity"; from: 0; to: 1; duration: 260; easing.type: Easing.OutCubic }
                        NumberAnimation { target: pageLoader; property: "y"; from: 18; to: 0; duration: 380; easing.type: Easing.OutExpo }
                    }
                }

                // close button
                Rectangle {
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 14
                    width: 32
                    height: 32
                    radius: 10
                    color: closeMa.containsMouse ? Theme.red : Theme.alpha(Theme.surface0, 0.8)
                    Behavior on color { ColorAnimation { duration: Theme.fast } }
                    Text {
                        anchors.centerIn: parent
                        text: "\u{f0156}"
                        color: closeMa.containsMouse ? Theme.crust : Theme.subtext0
                        font.family: Theme.font
                        font.pixelSize: 15
                    }
                    MouseArea {
                        id: closeMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.close()
                    }
                }

                // password prompt over the card (SettingsState.auth)
                SettingsAuth {
                    onOpenChanged: if (!open) card.forceActiveFocus()
                }
            }
        }
    }
}
