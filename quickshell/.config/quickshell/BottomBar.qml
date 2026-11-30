// Bottom bar — replaces the second waybar (bottom.jsonc + bottom.css).
//
// left:   this laptop's player (+ a small spectrum while it plays), the
//         phone's player, "---" when neither has anything, the Spotify login
//         prompt, the ⌃ chevron: the players deck (PlayersPopup — SUPER+M)
// centre: focus timer, weather, news (slides aside, or hides, when the sides
//         leave no room)
// right:  phone (KDE Connect), Tailscale, drives (only while a pendrive /
//         SD card / disk image is attached) | downloads (only while there are
//         any), tasks, keep-awake, power profile, wallpaper
//
// `qs ipc call bottombar toggle|open|close` (bottom-bar.sh) hides it;
// `qs ipc call bottombar menu phone|tailscale|focus|drives` opens a pill's menu;
// `qs ipc call players toggle|open|close` the players deck.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

PanelWindow {
    id: bar

    // popups keep this bar live; presses on it are announced (BarState):
    // pills report their own (Pill.qml), this catches the empty bar — it is
    // UNDER everything, so it only ever gets presses nothing else took
    Component.onCompleted: BarState.addBar(bar)
    // keyboard navigation between popups (BarState.navPopup / startNav)
    function navRoot() { return BarState.rootOf(barBg); }
    readonly property bool isTopBar: false
    // Esc reaching the bar (pointer over one of its popups): close them
    Shortcut {
        sequences: ["Escape"]
        context: Qt.WindowShortcut
        onActivated: BarState.escapePressed()
    }
    // keyboard navigation inside / between popups (PanelPopup.navKey): only
    // while a popup is open, so the bar never takes these keys otherwise
    Repeater {
        // (Tab / Shift+Tab / Ctrl+Tab / Ctrl+Shift+Tab are the key sink's
        // below: as Shortcuts, "Shift+Tab", "Backtab" and "Shift+Backtab" all
        // matched one Shift+Tab press — ambiguous, so Qt fired none of them;
        // the Ctrl+Shift+Tab Shortcut had the same problem)
        model: [["Return", Qt.Key_Return, 0], ["Enter", Qt.Key_Enter, 0], ["Space", Qt.Key_Space, 0],
                ["Left", Qt.Key_Left, 0], ["Right", Qt.Key_Right, 0], ["Up", Qt.Key_Up, 0], ["Down", Qt.Key_Down, 0],
                ["Ctrl+Left", Qt.Key_Left, Qt.ControlModifier], ["Ctrl+Right", Qt.Key_Right, Qt.ControlModifier],
                ["Ctrl+Up", Qt.Key_Up, Qt.ControlModifier], ["Ctrl+Down", Qt.Key_Down, Qt.ControlModifier]]
        delegate: Item {
            id: navKeyItem
            required property var modelData
            // Space / Enter / plain arrows belong to a text box being typed in
            readonly property bool textKey: ["Return", "Enter", "Space", "Left", "Right", "Up", "Down"].includes(modelData[0])
            Shortcut {
                enabled: BarState.activePopup !== null
                         && !(navKeyItem.textKey && BarState.activePopup.textTarget)
                sequences: [navKeyItem.modelData[0]]
                context: Qt.WindowShortcut
                onActivated: if (BarState.activePopup) BarState.activePopup.navKey(navKeyItem.modelData[1], navKeyItem.modelData[2])
            }
        }
    }
    Component.onDestruction: BarState.removeBar(bar)
    // Keys reaching the bar while one of the bar popups is open (Hyprland
    // gives them to a bar, not the popup): text goes on to the popup's
    // focused text box (Keys.forwardTo), (Ctrl+)(Shift+)Tab / Esc are
    // handled here whatever form they arrive in (the Shortcuts above cover
    // the rest)
    Item {
        id: keySink
        focus: true
        readonly property var target: BarState.activePopup && BarState.activePopup.isOpen ? BarState.activePopup : null
        // (Shift+)Tab never reaches the text box: a TextInput handed a Tab
        // moves Qt's focus itself, inside a popup window that isn't active
        // (no activeFocusItem), so the panel never heard of the move, kept
        // the text box as "where the keyboard is" and put it straight back
        // there — Tab was stuck in Tasks' "new task" field. tabCatch takes
        // it first and gives it to the panel's own Tab (sections).
        Keys.forwardTo: target && target.textTarget ? [tabCatch, target.textTarget] : []
        Item {
            id: tabCatch
            Keys.onPressed: ev => {
                if (ev.key === Qt.Key_Tab || ev.key === Qt.Key_Backtab) keySink.handle(ev);
                else ev.accepted = false;
            }
        }
        Keys.onPressed: ev => handle(ev)
        function handle(ev) {
            const p = target;
            if (!p) return;
            if (ev.modifiers & Qt.ControlModifier) {
                // Ctrl+Tab / Ctrl+Shift+Tab: the popup's menu tabs
                if (ev.key === Qt.Key_Tab || ev.key === Qt.Key_Backtab) {
                    BarState.tabPressed(ev.key === Qt.Key_Backtab || (ev.modifiers & Qt.ShiftModifier) ? -1 : 1);
                    ev.accepted = true;
                }
                return;
            }
            if (ev.key === Qt.Key_Escape) { if (typeof p.escapeKey === "function") p.escapeKey(); else p.close(); ev.accepted = true; }
            else if (ev.key === Qt.Key_Backtab || (ev.key === Qt.Key_Tab && (ev.modifiers & Qt.ShiftModifier)))
                ev.accepted = p.navKey(Qt.Key_Backtab, 0);
            else if (ev.key === Qt.Key_Tab) ev.accepted = p.navKey(Qt.Key_Tab, 0);
            // any other key (not typing into a text box): the panel's control may
            // take it (TaskCard: 0–3 / ! = priority)
            else if (!p.textTarget) ev.accepted = p.navKey(ev.key, ev.modifiers);
        }
    }
    MouseArea {
        id: barBg
        anchors.fill: parent
        z: -1000
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: ev => BarState.barPressed(BarState.rootOf(barBg), ev.x, ev.y)
        onWheel: ev => ev.accepted = false
    }

    // one per screen (shell.qml), all shown/hidden together; the focused
    // screen's owns the IPC target, the primary's runs the focus timer's
    // phase changes
    readonly property bool shown: BarState.bottomShown
    readonly property bool active: screen && screen.name === BarState.active
    readonly property bool primary: screen && screen.name === BarState.primary

    IpcHandler {
        target: "bottombar"
        enabled: bar.active
        function toggle(): void { BarState.bottomShown = !BarState.bottomShown; }
        function open(): void { BarState.bottomShown = true; }
        function close(): void { BarState.bottomShown = false; }
        // a pill's menu, for keybinds: phone | tailscale | focus | drives
        function menu(name: string): void {
            const p = { phone: phonePill, tailscale: tsPill, focus: focusPill, drives: drivesPill }[name];
            if (p) { BarState.bottomShown = true; p.toggleMenu(); }
            else if (name === "downloads" && downloads.shown) { BarState.bottomShown = true; dlPop.toggle(); }
        }
        // the focus timer, for keybinds: toggle | stop | skip
        function focus(cmd: string): void { focusPill.run([cmd || "toggle"]); }
    }

    // keyboard stops on the pills without a popup (Ctrl+arrows land here;
    // Enter = click, Esc = out)
    PillStop { pill: awake }
    PillStop { pill: profilePill }
    PillStop { pill: wallPill }

    // the players deck: laptop | phone columns, each with its own controls
    PlayersPopup {
        id: playersPop
        pill: menuChevron
        npLocal: local
        npRemote: remote
    }
    function togglePlayers() {
        if (!BarState.bottomShown) BarState.bottomShown = true;
        playersPop.toggle();
    }
    IpcHandler {
        target: "players"
        enabled: bar.active
        function toggle(): void { bar.togglePlayers(); }
        function open(): void { BarState.bottomShown = true; playersPop.open(); }
        function close(): void { playersPop.close(); }
        // what clicking a column does: that side's music panel (local | remote)
        function panel(side: string): void { playersPop.openPanel(side === "remote" ? remote : local); }
    }
    Connections {
        target: BarState
        enabled: bar.active
        function onPanelRequested(name, arg) { if (name === "players") bar.togglePlayers(); }
    }

    visible: shown
    anchors { bottom: true; left: true; right: true }
    implicitHeight: Theme.islands ? 42 : 40
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "qs-bottombar"    // layerrule blur-qs-bars
    color: "transparent"
    // winter theme: snow settles on the islands / the panel (WinterTrim)
    readonly property string winterTrim: "ledge"

    Rectangle {
        anchors.fill: parent
        visible: !Theme.islands
        color: Theme.alpha(Theme.base, 0.80)
        WinterTrim { ledgeRadius: 0 }
        Rectangle {
            anchors { left: parent.left; right: parent.right; top: parent.top }
            height: 1
            color: Theme.alpha(Theme.surface1, 0.7)
        }
    }

    // ── left: media ─────────────────────────────────────────────────────────
    // The players' titles are cut short ("…") so the group, with the timer /
    // weather / news island that follows it, still ends left of the right
    // group — two players (with ⇄ ⏮ ⏭ ⟲ each) used to push it off the bar.
    // Shared fairly: a short title keeps all of its width, the other gets the rest.
    readonly property real minTitle: 90
    readonly property real leftRoom: rightGroup.x - 12 - centreGroup.width - 12 - leftGroup.x
    // the left group's width without the two titles — summed from where
    // each part is heading, not from the laid-out widths (those lag a frame
    // behind and fed back into the titles: the row jittered and overlapped)
    readonly property real leftFixed: 2 * leftGroup.pad
        + (local.visible ? local.chromeWidth : 0)
        + (local.visible && remote.visible ? 6 : 0)
        + (remote.visible ? remote.chromeWidth : 0)
        + nothingPill.implicitWidth + spotifyLogin.implicitWidth + menuChevron.implicitWidth
    // the titles at their shortest (minTitle each)
    readonly property real titleFloor: (local.visible ? minTitle : 0) + (remote.visible ? minTitle : 0)
    // the timer / weather / news island stays when the titles can shrink
    // enough to make room for it; only when even the shortest titles can't
    // (a busy right side — a download's speed, the phone, Tailscale) does it
    // fade out, and the titles take its place back. Decided from the
    // predicted widths, never the laid-out ones: the island's laid-out width
    // collapsed while hidden, which freed room for the titles, which kept it
    // hidden (it only came back after a big change on the right)
    readonly property bool centreFits: leftRoom - leftFixed >= titleFloor
    readonly property var titleWidths: {
        const a = local.visible ? local.naturalTextWidth : 0;
        const b = remote.visible ? remote.naturalTextWidth : 0;
        // no island: the titles may go below minTitle, down to the 40 px
        // NowPlaying allows, before they'd run into the right group
        const room = centreFits ? leftRoom - leftFixed
                   : Math.max(leftRoom + centreGroup.width + 12 - leftFixed,
                              (local.visible ? 40 : 0) + (remote.visible ? 40 : 0));
        if (a + b <= room) return [a, b];
        if (!remote.visible) return [room, 0];
        if (!local.visible) return [0, room];
        const half = room / 2;
        if (a <= half) return [a, room - a];
        if (b <= half) return [room - b, b];
        return [half, half];
    }

    Island {
        id: leftGroup
        x: Theme.islands ? 10 : 6
        anchors.verticalCenter: parent.verticalCenter
        spacing: 0

        // no spectrum bars beside the players (Visualizer.qml is unused):
        // each player's progress line carries waves instead (SeekWaves in
        // NowPlaying.qml) — the laptop's to its audio, the phone's a loop
        NowPlaying { id: local; scope: "local"; maxTextWidth: bar.titleWidths[0] }
        Item { width: 6; height: 1; visible: local.visible && remote.visible }
        NowPlaying { id: remote; scope: "remote"; maxTextWidth: bar.titleWidths[1] }

        // Nothing playing anywhere: a faint, empty progress line — the "no
        // player is open" sign. Not clickable.
        Pill {
            id: nothingPill
            shown: !local.visible && !remote.visible
            label: "---"
            fg: Theme.overlay0
            interactive: false
            padLeft: 6
            padRight: 6
            marginH: 0
            progress: 0
            tip: "Nothing playing"
            tipEdge: Edges.Top
        }

        ScriptPill {
            id: spotifyLogin
            command: [Theme.hypr + "/spotify-remote.py", "watch", "3"]
            interval: 0
            pokable: true
            defaultFg: Theme.green
            colors: ({ login: Theme.overlay0, paused: Theme.subtext0 })
            padLeft: 12
            padRight: 12
            marginH: 2
            tipEdge: Edges.Top
            pillId: "spotify"
            onClicked: button => PillClicks.dispatch("spotify", button, {
                login: () => { Theme.exec(Theme.hypr + "/spotify-remote.py login"); spotifyLogin.poke(); }
            })
            // one action (log in, in a browser): a keyboard stop, no panel
            PillStop { pill: spotifyLogin }
        }

        Pill {
            id: menuChevron
            label: "\u{f0143}"                     // md-chevron_up
            // the accent (the deck spans both players); hover fills in it
            fg: Theme.accent
            hoverFg: Theme.crust
            hoverBg: Theme.accent
            fontSize: 15
            padLeft: 8
            padRight: 8
            marginH: 2
            tip: "Players — laptop & phone  ·  SUPER+M" + PillClicks.hintLine("players")
            tipEdge: Edges.Top
            // what each button does on the bars' pills: PillClicks (Settings › Pills)
            pillId: "players"                    // wheel: Settings › Pills
            onClicked: button => PillClicks.dispatch("players", button, {
                deck: () => bar.togglePlayers(),
                pauseall: () => Theme.exec("playerctl -a pause")
            })
        }
    }

    // ── centre: focus timer · weather · news ───────────────────────────────────────
    // Right after the players (since 2026-11-08 — it was centred): it moves
    // along as they grow (a second player, a longer title) and shrink.
    // Hidden only when there is no room for it at all.
    Island {
        id: centreGroup
        readonly property real minX: leftGroup.x + leftGroup.width + 12
        readonly property real maxX: rightGroup.x - 12 - width
        // never over the right group, even while the titles animate shorter
        x: Math.round(Math.min(minX, maxX))
        // faded out, not visible: false — a hidden island measures 0 wide
        // (its pills read as invisible), which is what kept it away.
        // Disabled too: no hover / clicks / keyboard stops while gone.
        opacity: bar.centreFits ? 1 : 0
        enabled: bar.centreFits
        Behavior on opacity { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }
        anchors.verticalCenter: parent.verticalCenter
        spacing: 0

        FocusPill { id: focusPill; primary: bar.primary }

        // Open-Meteo; the script caches 15 min, so the 60 s poll is free
        ScriptPill {
            id: weather
            command: [Theme.hypr + "/weather.py", "status"]
            interval: 60000
            // accent; grey only when there is no (fresh) data
            defaultFg: Theme.accent
            colors: ({ unset: Theme.overlay0, error: Theme.overlay0, stale: Theme.subtext0 })
            // hover fills the pill in its current colour with dark text
            hoverFg: Theme.crust
            hoverBg: fg
            padLeft: 10
            padRight: 12
            marginH: 2
            tipEdge: Edges.Top
            // click: the weather panel (WeatherPopup.qml); right-click: the
            // same panel on its place picker
            pillId: "weather"
            onClicked: button => PillClicks.dispatch("weather", button, {
                panel: () => weatherPop.toggle(),
                place: () => weatherPop.togglePlace(),
                refresh: () => { if (!weatherFetch.running) weatherFetch.running = true; }
            })
            WeatherPopup { id: weatherPop; pill: weather; pillRef: weather }
            Process {
                id: weatherFetch
                command: [Theme.hypr + "/weather.py", "refresh"]
                onExited: weather.refresh()
            }
        }

        // headlines (hypr/news.py: RSS, cached 20 min — the 10 min poll only
        // fetches when the current category is stale).
        ScriptPill {
            id: news
            command: [Theme.hypr + "/news.py", "status"]
            interval: 600000
            // accent, like the weather; grey only when there's nothing to show
            defaultFg: Theme.accent
            colors: ({ empty: Theme.overlay0 })
            hoverFg: Theme.crust
            hoverBg: fg
            padLeft: 9
            padRight: 11
            marginH: 2
            tipEdge: Edges.Top
            // click: the news panel (NewsPopup.qml) — category ▾ + sub-category chips
            pillId: "news"
            onClicked: button => PillClicks.dispatch("news", button, {
                panel: () => newsPop.toggle(),
                refresh: () => { if (!newsFetch.running) newsFetch.running = true; }
            })
            NewsPopup { id: newsPop; pill: news; pillRef: news }
            // unseen headlines: a dot on the icon's top-right corner (a 0×0
            // holder, so the pill doesn't grow)
            Item {
                x: news.labelItem.implicitWidth
                y: 11
                width: 0
                height: 0
                Rectangle {
                    readonly property bool on: news.classes.includes("fresh")
                    x: -width / 2
                    y: -height / 2
                    width: 8
                    height: 8
                    radius: 4
                    color: Theme.red
                    border.width: 1.5
                    border.color: Theme.crust
                    opacity: on ? 1 : 0
                    scale: on ? 1 : 0.3
                    Behavior on opacity { NumberAnimation { duration: 200 } }
                    Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
                }
            }
            Process {
                id: newsFetch
                command: [Theme.hypr + "/news.py", "refresh", ""]
                onExited: news.refresh()
            }
        }
    }

    // ── right ───────────────────────────────────────────────────────────────
    Row {
        id: rightGroup
        anchors.right: parent.right
        anchors.rightMargin: Theme.islands ? 10 : 6
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.islands ? 10 : 6

        // devices: the phone and the tailnet
        Island {
            anchors.verticalCenter: parent.verticalCenter
            visible: phonePill.shown || tsPill.shown || drivesPill.shown
            spacing: 0

            PhonePill { id: phonePill }
            TailscalePill { id: tsPill }
            DrivesPill { id: drivesPill }
        }

        Island {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 0

            // dl-popup downloads (aria2 + JDownloader), hidden when idle. The
            // ▰▱ meter is drawn as a real line under the text instead. (Moved
            // here from the top bar 2026-10-11.)
            ScriptPill {
                id: downloads
                // long-running: `bar` every 2 s in one process (pokable: a
                // click re-polls at once)
                command: [Theme.home + "/.local/bin/dl-popup", "watch", "2"]
                interval: 0
                pokable: true
                // idle (nothing downloading): just the download glyph, dimmed —
                // the pill stays, so the panel (finished ones too) is a click away
                readonly property bool idle: rawText === "" || classes.includes("hidden") || classes.includes("idle")
                textFilter: t => idle ? "\u{f01da}" : downloads.fit(t.replace(/\s*[▰▱]+/, ""))
                // At most maxLen characters (~265 px), so the players, the
                // timer / weather / news island and the other pills all stay
                // readable however busy the downloads get. Over the limit, the
                // wordy part (the "pip install" / "conda env create" label)
                // is shortened with "…" first, so the numbers — size, speed,
                // ×N — stay; only if that isn't enough is the end cut. The
                // tooltip always has the whole thing.
                readonly property int maxLen: 34
                function fit(t) {
                    const maxLen = downloads.maxLen;
                    if (t.length <= maxLen) return t;
                    const parts = t.split("  ");
                    let i = 0;
                    for (let k = 1; k < parts.length; k++)
                        if (parts[k].length > parts[i].length) i = k;
                    const keep = parts[i].length - (t.length - maxLen) - 1;
                    if (keep >= 3) parts[i] = parts[i].slice(0, keep).replace(/\s+$/, "") + "…";
                    const out = parts.join("  ");
                    return out.length <= maxLen ? out : out.slice(0, maxLen - 1).replace(/\s+$/, "") + "…";
                }
                defaultFg: idle ? Theme.overlay1 : Theme.sapphire
                colors: ({ paused: Theme.subtext0 })
                // hover fills the pill in its text colour with dark text
                hoverFg: Theme.crust
                hoverBg: fg
                progress: json.percentage !== undefined && !hovered ? json.percentage / 100 : -1
                padLeft: 12
                padRight: 12
                marginH: 2
                tipEdge: Edges.Top
                // always on the bar (idle: the glyph); was: only while downloading
                shown: true
                pillId: "downloads"
                onClicked: button => PillClicks.dispatch("downloads", button, {
                    menu: () => dlPop.toggle(),
                    fuzzel: () => { Theme.exec(Theme.home + "/.local/bin/dl-popup status"); downloads.poke(); },
                    pause: () => { Theme.exec(Theme.home + "/.local/bin/dl-popup bar-toggle"); downloads.poke(); }
                })

                // the downloads panel (DownloadsPopup.qml)
                DownloadsPopup {
                    id: dlPop
                    pill: downloads
                    scriptPill: downloads
                }
                // a new download from the browser (DownloadAskPopup.qml,
                // `dl-popup add` → `ask PATH`)
                DownloadAskPopup {
                    id: askPop
                    pill: downloads
                }
                IpcHandler {
                    target: "downloads"
                    enabled: bar.active
                    function toggle(): void { BarState.bottomShown = true; dlPop.toggle(); }
                    function open(): void { BarState.bottomShown = true; dlPop.open(); }
                    function close(): void { dlPop.close(); }
                    // sample cards (nothing real happens), to see the panel idle
                    function demo(): void { BarState.bottomShown = true; dlPop.demo = true; Qt.callLater(dlPop.open); }
                    // dl-popup add: show the new-download panel for the request
                    // in PATH (answer → PATH.reply)
                    function ask(path: string): string { BarState.bottomShown = true; askPop.ask(path); return "ok"; }
                    // close it unanswered (= cancel)
                    function dismiss(): void { askPop.close(); }
                    // the request the panel is answering ("" = none), so
                    // dl-popup can tell a reload / crash lost its popup
                    function asking(): string { return askPop.reqPath; }
                }
            }
            Item { width: 6; height: 1; visible: downloads.shown }

            // Tasks: click = the tasks panel (TasksPopup.qml — the whole
            // panel: tasks, done, the day's log, history), right-click = the
            // same with "new task" focused. `qs ipc call tasks toggle|open|add|close`
            // (SUPER+T and reminders' "Open tasks" go through `tasks.py toggle`,
            // which calls this; the GTK panel only stands in when the shell is down).
            ScriptPill {
                id: tasksPill
                command: [Theme.hypr + "/tasks.py", "watch", "2"]
                interval: 0
                pokable: true
                colors: ({ pending: Theme.peach, "due-soon": Theme.yellow, overdue: Theme.red, clear: Theme.green, empty: Theme.overlay0, error: Theme.red })
                // hover fills the pill in its text colour with dark text
                hoverFg: Theme.crust
                hoverBg: fg
                padLeft: 14
                padRight: 14
                marginH: 2
                tipEdge: Edges.Top
                pillId: "tasks"
                onClicked: button => PillClicks.dispatch("tasks", button, {
                    panel: () => tasksPop.toggle(),
                    add: () => { tasksPop.open(); tasksPop.focusAdd(); }
                })

                TasksPopup {
                    id: tasksPop
                    pill: tasksPill
                    scriptPill: tasksPill
                }
                IpcHandler {
                    target: "tasks"
                    enabled: bar.active
                    function toggle(): void { BarState.bottomShown = true; tasksPop.toggle(); }
                    function open(): void { BarState.bottomShown = true; tasksPop.open(); }
                    function add(): void { BarState.bottomShown = true; tasksPop.open(); tasksPop.focusAdd(); }
                    function close(): void { tasksPop.close(); }
                    // tasks | done | log | history
                    function tab(name: string): void { BarState.bottomShown = true; tasksPop.open(); tasksPop.showTab(name); }
                }
            }

            // Keep the screen awake: a Wayland idle inhibitor, which hypridle
            // honours (the same protocol waybar's idle_inhibitor used).
            Pill {
                id: awake
                // shared by every screen's bar, kept across config reloads
                readonly property bool on: BarState.keepAwake
                label: on ? "\u{f0176}" : "\u{f0faa}"
                // accent icon either way (the glyph tells on from off); hover
                // fills the pill accent with a dark icon, like the power pill
                fg: Theme.accent
                hoverFg: Theme.crust
                hoverBg: Theme.accent
                fontSize: 15
                padLeft: 10
                padRight: 10
                marginH: 2
                tip: (on ? "Screen stays awake" : "Screen may sleep / lock") + PillClicks.hintLine("awake")
                tipEdge: Edges.Top
                pillId: "awake"                    // wheel: Settings › Pills
                onClicked: button => PillClicks.dispatch("awake", button, { toggle: () => BarState.keepAwake = !on })

                IdleInhibitor {
                    window: bar
                    enabled: awake.on
                }
            }

            ScriptPill {
                // long-running: a line per profile change (D-Bus), so a click
                // shows the new profile at once instead of at the next poll
                command: [Theme.hypr + "/power-profile.sh", "watch"]
                interval: 0
                defaultFg: Theme.green
                colors: ({ balanced: Theme.blue, performance: Theme.peach })
                // saver / balanced / performance: green / blue / orange
                // text; hover fills the pill in that colour with dark text
                hoverFg: Theme.crust
                hoverBg: fg
                padLeft: 10
                padRight: 10
                marginH: 2
                tipEdge: Edges.Top
                id: profilePill
                pillId: "profile"
                onClicked: button => PillClicks.dispatch("profile", button, {
                    next: () => { Theme.exec(Theme.hypr + "/power-profile.sh next"); profilePill.poke(); },
                    battery: () => Theme.exec(Theme.home + "/.local/bin/qs ipc call sysinfo toggle battery")
                })
            }

            ScriptPill {
                command: [Theme.hypr + "/wallpaper-control.sh", "status"]
                interval: 2000
                maxChars: 48
                defaultFg: Theme.accent
                colors: ({ paused: Theme.overlay0 })
                hoverFg: Theme.crust
                hoverBg: Theme.accent
                padLeft: 10
                padRight: 10
                marginH: 2
                tipEdge: Edges.Top
                id: wallPill
                pillId: "wallpaper"
                onClicked: button => PillClicks.dispatch("wallpaper", button, {
                    toggle: () => { Theme.exec(Theme.hypr + "/wallpaper-control.sh toggle"); wallPill.poke(); },
                    picker: () => Theme.exec(Theme.home + "/.local/bin/qs ipc call wallpicker toggle desktop")
                })
            }
        }
    }
}
