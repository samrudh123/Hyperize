// Settings › Appearance: desktop theme (set-theme.sh), accent colour
// (set-accent.sh), wallpaper and lock screen (the Quickshell pickers), font.
import QtQuick
import Quickshell
import Quickshell.Io

SettingsPage {
    id: page
    title: "Appearance"
    subtitle: "Theme, accent colour, transparency, top bar, wallpaper and font — the whole desktop follows."

    // every theme, dark and light (rice-theme.py list); the grid shows the
    // current mode's
    property var allThemes: []
    readonly property var themes: allThemes.filter(t => (t.mode || "dark") === Theme.mode)
    property string pendingTheme: ""
    property string pendingMode: ""
    property string pendingAccent: ""
    Process {
        running: true
        command: ["/usr/bin/python3", Theme.hypr + "/rice-theme.py", "list"]
        stdout: StdioCollector {
            onStreamFinished: { try { page.allThemes = JSON.parse(text); } catch (e) {} }
        }
    }
    // a theme / accent switch takes a few seconds (it re-renders every app)
    onPendingThemeChanged: if (pendingTheme) pendTimer.restart()
    onPendingModeChanged: if (pendingMode) pendTimer.restart()
    Connections {
        target: Theme
        function onThemeIdChanged() { page.pendingTheme = ""; page.pendingMode = ""; }
        function onAccentChanged() { page.pendingAccent = ""; }
    }
    Timer { id: pendTimer; interval: 15000; onTriggered: { page.pendingTheme = ""; page.pendingAccent = ""; page.pendingMode = ""; } }

    readonly property var accentRoles: ["rosewater", "flamingo", "pink", "mauve", "red", "maroon", "peach",
                                        "yellow", "green", "teal", "sky", "sapphire", "blue", "lavender"]
    function hex(c) { return c.toString().slice(1, 7).toLowerCase(); }

    // ── themes ───────────────────────────────────────────────────────────────
    SettingsCard {
        title: "Theme"
        icon: "\u{f050e}"
        SettingsRow {
            icon: Theme.light ? "\u{f05a8}" : "\u{f0594}"
            title: "Mode"
            subtitle: (page.pendingMode ? "Switching to " + page.pendingMode + "…"
                       : Theme.light ? "Light — light paper, dark ink" : "Dark — the default")
                      + "  ·  each theme has both; bars, windows, terminal and apps follow"
            keywords: "mode dark light day night latte dawn lotus contrast"
            Segmented {
                id: modeSeg
                anchors.verticalCenter: parent.verticalCenter
                width: 200
                height: 32
                options: ["\u{f0594}  Dark", "\u{f05a8}  Light"]
                currentIndex: Theme.light ? 1 : 0
                // Dark → Light asks for the password first (the joke gate,
                // SettingsAuth); "Light" stays highlighted while it's up
                property bool asking: false
                onOptimisticChanged: if (asking && optimistic !== 1) optimistic = 1
                onSelected: i => {
                    const m = i === 1 ? "light" : "dark";
                    if (m === Theme.mode || asking) return;
                    const go = () => {
                        page.pendingMode = m;
                        Theme.exec(Theme.hypr + "/set-theme.sh --mode " + m);
                    };
                    if (m !== "light") { go(); return; }
                    const seg = modeSeg;
                    seg.asking = true;
                    SettingsState.auth = {
                        title: "Authenticate with password",
                        message: "Epilepsy warning for Buffaloes!!!",
                        onSuccess: () => { seg.asking = false; seg.optimistic = 1; go(); },
                        onCancel: () => { seg.asking = false; seg.optimistic = -1; }
                    };
                }
            }
        }
        SettingsRow {
            icon: "\u{f03d8}"
            title: "Desktop theme"
            subtitle: Theme.themeName + (page.pendingTheme ? "  ·  switching…" : "") + "  ·  also SUPER+SHIFT+T"
            keywords: "colours palette catppuccin tokyo gruvbox nord rose pine everforest dracula kanagawa latte dawn lotus alucard winter season"
            last: true
            IconBtn {
                text: "Open picker"
                icon: "\u{f0e51}"
                onClicked: { SettingsState.closeRequested(); Theme.exec("~/.local/bin/qs ipc call themepicker toggle"); }
            }
        }
        Item {
            visible: SettingsState.query === "" || "theme colours palette catppuccin tokyo gruvbox nord rose pine everforest dracula kanagawa latte dawn lotus alucard winter season light dark mode".includes(SettingsState.query.toLowerCase())
            width: parent.width
            height: themeGrid.height + 14
                Grid {
                    id: themeGrid
                    columns: 4
                    spacing: 10
                    width: parent.width - 28
                    x: 14
                    Repeater {
                        model: page.themes
                        delegate: Rectangle {
                            id: tcard
                            required property var modelData
                            readonly property bool cur: modelData.id === Theme.themeId
                            readonly property bool busy: modelData.id === page.pendingTheme
                            width: (themeGrid.width - 3 * 10) / 4
                            height: 64
                            radius: 12
                            color: modelData.base
                            border.width: cur ? 2 : 1
                            border.color: cur ? Theme.accent : tma.containsMouse ? modelData.overlay0 : modelData.surface0
                            Behavior on border.color { ColorAnimation { duration: Theme.fast } }
                            scale: tma.pressed ? 0.97 : 1
                            Behavior on scale { NumberAnimation { duration: 120 } }

                            Text {
                                x: 12
                                y: 10
                                width: parent.width - 24
                                text: tcard.modelData.name
                                elide: Text.ElideRight
                                color: tcard.modelData.text
                                font.family: Theme.font
                                font.pixelSize: 12
                                font.weight: Font.Bold
                            }
                            Row {
                                x: 12
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 12
                                spacing: 4
                                Repeater {
                                    model: ["red", "peach", "yellow", "green", "blue", "mauve"]
                                    delegate: Rectangle {
                                        required property var modelData
                                        width: 11; height: 11; radius: 6
                                        color: tcard.modelData[modelData]
                                    }
                                }
                            }
                            Text {
                                visible: tcard.cur || tcard.busy
                                anchors.right: parent.right
                                anchors.rightMargin: 10
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 8
                                text: tcard.busy ? "\u{f051f}" : "\u{f012c}"
                                color: Theme.accent
                                font.family: Theme.font
                                font.pixelSize: 15
                            }
                            MouseArea {
                                id: tma
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (tcard.cur) return;
                                    page.pendingTheme = tcard.modelData.id;
                                    Theme.exec(Theme.hypr + "/set-theme.sh " + tcard.modelData.id);
                                }
                            }
                        }
                    }
                }
        }
    }

    // ── season (SeasonState.qml) ────────────────────────────────────────────
    SettingsCard {
        title: "Season"
        icon: "\u{f0717}"
        SettingsRow {
            icon: "\u{f0f36}"
            title: "Winter"
            subtitle: SeasonState.winter
                      ? Theme.themeName + " is on  ·  pick any other theme to go back (snow and the winter wallpaper go with it)"
                      : "A seasonal theme: icy palette, falling snow, snow on windows and panels, an idle snow-in, frost, fairy lights"
            keywords: "season winter snow christmas holiday festive seasonal"
            IconBtn {
                anchors.verticalCenter: parent.verticalCenter
                readonly property var prev: page.allThemes.find(t => t.id === SeasonState.prevTheme)
                text: SeasonState.winter ? "Back to " + (prev ? prev.name : "Catppuccin Mocha")
                                         : Theme.light ? "Winter Day" : "Winter Night"
                icon: SeasonState.winter ? "\u{f050e}" : "\u{f0717}"
                onClicked: {
                    const back = SeasonState.prevTheme + (Theme.light ? "-light" : "");
                    const id = SeasonState.winter ? back : (Theme.light ? "winter-light" : "winter");
                    page.pendingTheme = id;
                    Theme.exec(Theme.hypr + "/set-theme.sh " + id);
                }
            }
        }
        Repeater {
            model: [
                { k: "snow", icon: "\u{f0717}", t: "Snowfall", s: "Flakes drift down over the desktop, gusting now and then  ·  stops on low battery and under fullscreen" },
                { k: "cursor", icon: "\u{f01bf}", t: "Snow parts around the pointer", s: "Flakes swerve away from the mouse as it moves" },
                { k: "caps", icon: "\u{f05b6}", t: "Snow settles", s: "Builds up on the tops of windows, bar panels and the bottom bar's islands; falls off when they move, close or collapse" },
                { k: "idle", icon: "\u{f0f36}", t: "Snowed in when idle", s: "Left alone, the screen frosts over and fills with snow; move the mouse to wipe it away (hold Shift to move without wiping while the snow keeps piling up — draw in the snow)  ·  never while a video plays" },
                { k: "frost", icon: "\u{f05a3}", t: "Frosted panels", s: "Ice feathers in the corners of the bar panels" },
                { k: "lights", icon: "\u{f0335}", t: "Fairy lights", s: "Twinkling lights strung along the top bar" },
                { k: "wallpaper", icon: "\u{f0e09}", t: "Seasonal wallpaper", s: "Winter Day: a lone tree in snow (Winter Night keeps yours)  ·  your own wallpaper comes back after" }
            ]
            delegate: SettingsRow {
                required property var modelData
                icon: modelData.icon
                title: modelData.t
                subtitle: modelData.s
                keywords: "season winter snow " + modelData.k
                Toggle {
                    anchors.verticalCenter: parent.verticalCenter
                    checked: SeasonState.opt(modelData.k, true)
                    onToggled: v => SeasonState.set(modelData.k, v)
                }
            }
        }
        SettingsRow {
            icon: "\u{f0f29}"
            title: "How much snow"
            subtitle: "Snowfall density"
            keywords: "season winter snow density heavy light amount"
            Segmented {
                anchors.verticalCenter: parent.verticalCenter
                width: 240
                height: 32
                options: ["Light", "Normal", "Heavy"]
                readonly property var values: [0.5, 1, 1.7]
                currentIndex: SeasonState.density < 0.75 ? 0 : SeasonState.density > 1.3 ? 2 : 1
                onSelected: i => SeasonState.set("density", values[i])
            }
        }
        SettingsRow {
            icon: "\u{f00e3}"
            title: "Wipe brush " + SeasonState.brushPx + " px"
            subtitle: "How wide the pointer clears the idle snow  ·  over the snow: hold Shift and scroll up / down to resize it (a ring shows it)  ·  default " + SeasonState.brushDefault + " px"
            keywords: "season winter snow brush size cursor pointer wipe clear shift scroll"
            last: true
            Stepper {
                anchors.verticalCenter: parent.verticalCenter
                width: 130
                value: SeasonState.brushPx
                min: SeasonState.brushMin
                max: SeasonState.brushMax
                stepSize: 10
                onEdited: v => SeasonState.setBrush(v)
            }
        }
    }

    // ── New Year (NewYearState.qml) ─────────────────────────────────────────
    SettingsCard {
        title: "New Year"
        icon: "\u{f1a43}"
        SettingsRow {
            icon: "\u{f1a43}"
            title: "New Year " + NewYearState.year
            subtitle: "A countdown and fireworks at midnight, then gold lights, confetti and idle fireworks all of Jan 1 (click the clock for a rocket)  ·  on any theme"
            keywords: "season new year 2027 fireworks countdown confetti party holiday festive"
            IconBtn {
                anchors.verticalCenter: parent.verticalCenter
                text: NewYearState.previewing ? "Stop" : "Preview"
                icon: NewYearState.previewing ? "\u{f04db}" : "\u{f040a}"
                enabled: NewYearState.enabled
                onClicked: {
                    if (NewYearState.previewing) { NewYearState.stop(); return; }
                    SettingsState.closeRequested();
                    NewYearState.preview();
                }
            }
            Toggle {
                anchors.verticalCenter: parent.verticalCenter
                checked: NewYearState.enabled
                onToggled: v => SeasonState.set("newyear", v)
            }
        }
        SettingsRow {
            icon: "\u{f04b2}"
            title: "Idle fireworks start after " + SeasonState.fmtSecs(SeasonState.fireworksAfter)
            subtitle: "No input for this long on Jan 1 (never while a video plays)  ·  default " + SeasonState.fmtSecs(SeasonState.fireworksDefault)
            keywords: "season new year 2027 idle fireworks timer time seconds delay inactive"
            last: true
            Stepper {
                anchors.verticalCenter: parent.verticalCenter
                width: 130
                value: SeasonState.fireworksAfter
                min: 15
                max: 900
                stepSize: 15
                onEdited: v => SeasonState.set("newyearIdle", v)
            }
        }
    }

    // ── winter timers (SeasonState.timerDefaults) ────────────────────────────
    SettingsCard {
        title: "Winter timers"
        icon: "\u{f051b}"
        Repeater {
            model: [
                { k: "idleAfter", min: 15, max: 900, step: 15, icon: "\u{f04b2}", t: "Snow-in starts after",
                  s: "No input for this long and frost creeps in from the edges (never while a video plays)" },
                { k: "fillSecs", min: 30, max: 900, step: 10, icon: "\u{f0598}", t: "Screen fills with snow in",
                  s: "From the start of the snow-in to a screen full of snow" },
                { k: "meltAfter", min: 2, max: 120, step: 1, icon: "\u{f058c}", t: "Wiped snow melts after",
                  s: "Back at the desk: what you didn't wipe melts this long after your last move (or once most of it is wiped)" },
                { k: "drawStay", min: 3, max: 600, step: 5, icon: "\u{f0f49}", t: "A drawing stays for",
                  s: "Once Shift was used on the snow, it waits this long after your last move before melting" },
                { k: "drawFade", min: 1, max: 120, step: 1, icon: "\u{f051f}", t: "A drawing melts over",
                  s: "How slowly it fades away; move the mouse or hold Shift meanwhile and it comes back" },
                { k: "refillSecs", min: 5, max: 300, step: 5, icon: "\u{f0f36}", t: "Strokes snow over in",
                  s: "While Shift is held (or when you go idle again), fresh snow fills the wiped strokes in" },
                { k: "settleSecs", min: 20, max: 900, step: 20, icon: "\u{f13ab}", t: "Snow on windows builds up in",
                  s: "Time to a full layer on a window; the bottom bar takes ¾ of it, bar panels ¼" }
            ]
            delegate: SettingsRow {
                id: trow
                required property var modelData
                readonly property real cur: SeasonState[modelData.k]
                icon: modelData.icon
                title: modelData.t + " " + SeasonState.fmtSecs(cur)
                subtitle: modelData.s + "  ·  default " + SeasonState.fmtSecs(SeasonState.timerDefaults[modelData.k])
                keywords: "winter timers snow timers season time seconds delay melt shift draw " + modelData.k
                Stepper {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 130
                    value: Math.round(trow.cur)
                    min: trow.modelData.min
                    max: trow.modelData.max
                    stepSize: trow.modelData.step
                    onEdited: v => SeasonState.set(trow.modelData.k, v)
                }
            }
        }
        SettingsRow {
            icon: "\u{f099b}"
            title: "Default timers"
            subtitle: SeasonState.timersCustom ? "Put every winter timer back to its default" : "All timers are at their defaults"
            keywords: "winter timers snow timers season reset default"
            last: true
            IconBtn {
                anchors.verticalCenter: parent.verticalCenter
                text: "Reset"
                icon: "\u{f099b}"
                enabled: SeasonState.timersCustom
                onClicked: SeasonState.resetTimers()
            }
        }
    }

    // ── accent ───────────────────────────────────────────────────────────────
    SettingsCard {
        title: "Accent colour"
        icon: "\u{f0266}"
        SettingsRow {
            icon: "\u{f0266}"
            iconColor: Theme.accent
            title: "Accent"
            subtitle: Theme.accent + (page.pendingAccent ? "  ·  applying…" : "") + "  ·  also SUPER+ALT+C"
            keywords: "highlight colour color tint"
            last: true
            Flow {
                width: 15 * 30
                spacing: 6
                Repeater {
                    model: page.accentRoles
                    delegate: Rectangle {
                        required property var modelData
                        readonly property color c: Theme[modelData]
                        readonly property bool cur: page.hex(c) === page.hex(Theme.accent)
                        width: 24
                        height: 24
                        radius: 12
                        color: c
                        border.width: cur ? 3 : 0
                        border.color: Theme.text
                        scale: am.containsMouse ? 1.18 : 1
                        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                        MouseArea {
                            id: am
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                page.pendingAccent = page.hex(parent.c);
                                pendTimer.restart();
                                Theme.exec(Theme.hypr + "/set-accent.sh " + page.hex(parent.c));
                            }
                        }
                        Tooltip { target: parent; text: modelData; shown: am.containsMouse }
                    }
                }
                IconBtn {
                    size: 24
                    iconSize: 13
                    icon: "\u{f020a}"
                    tip: "Any colour…"
                    onClicked: { SettingsState.closeRequested(); Theme.exec("/usr/bin/python3 " + Theme.hypr + "/accent-picker.py"); }
                }
            }
        }
    }

    // ── transparency ─────────────────────────────────────────────────────────
    SettingsCard {
        title: "Transparency"
        icon: "\u{f1853}"
        SettingsRow {
            icon: "\u{f1853}"
            title: "Panels & popups"
            subtitle: Math.round(opac.dragging ? 35 + opac.dragValue * 65 : Theme.panelOpacity * 100) + "%  ·  this window and every bar popup "
                    + "(sound, Wi-Fi, tasks, power, music…)" + (page.blurOn ? " — blurred behind" : "")
            keywords: "transparency opacity translucent glass blur see-through alpha"
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 10
                Slider {
                    id: opac
                    width: 240
                    anchors.verticalCenter: parent.verticalCenter
                    // 35–100 %: lower and the popups fall under the bars'
                    // blur ignore_alpha (0.3) and lose their frosting
                    step: 1 / 13               // = 5 % per wheel notch
                    value: (Theme.panelOpacity * 100 - 35) / 65
                    onMoved: v => { opacTimer.pct = 35 + Math.round(v * 65); opacTimer.restart(); }
                    Timer {
                        id: opacTimer
                        property int pct: 100
                        interval: 40
                        onTriggered: Theme.setPanelOpacity(pct)
                    }
                }
                IconBtn {
                    anchors.verticalCenter: parent.verticalCenter
                    size: 28
                    icon: "\u{f0450}"
                    tip: "Solid (100 %)"
                    enabled: Theme.panelOpacity < 0.999
                    onClicked: Theme.setPanelOpacity(100)
                }
            }
        }
        SettingsRow {
            icon: "\u{f00b5}"
            title: "Blur"
            subtitle: (page.blurOn ? "Frosted glass behind windows, bars, popups and the dock"
                                   : "Off — see-through surfaces show what's behind them sharply")
                    + "  ·  also SUPER+ALT+B  ·  always off while unplugged at 20 % or less"
            keywords: "blur frosted glass transparency battery"
            Toggle {
                anchors.verticalCenter: parent.verticalCenter
                checked: page.blurOn
                onToggled: v => Theme.exec(Theme.hypr + "/blur.sh set " + (v ? "on" : "off"))
            }
        }
        SettingsRow {
            icon: "\u{f05b2}"
            title: "Windows"
            subtitle: "SUPER+SHIFT+Scroll over a window changes its transparency; its OSD can make that the app's default"
            keywords: "transparency opacity window app"
            last: true
        }
    }

    // ── top bar ──────────────────────────────────────────────────────────────
    SettingsCard {
        title: "Top bar"
        icon: "\u{f0570}"
        SettingsRow {
            icon: "\u{f0570}"
            title: "Workspaces always shown"
            subtitle: (Theme.wsShown === 1 ? "Workspace 1" : "Workspaces 1–" + Theme.wsShown)
                    + " stay in the bar even when empty; others appear while they have windows"
            keywords: "workspaces persistent count number top bar empty"
            last: true
            Stepper {
                anchors.verticalCenter: parent.verticalCenter
                width: 130
                value: Theme.wsShown
                min: 1
                max: 10
                onEdited: v => Theme.setWsShown(v)
            }
        }
    }

    // blur on/off: hypr/blur.sh writes blur.conf (sourced by hyprland.conf);
    // low battery turns blur off without touching it (battery-saver.py)
    FileView {
        id: blurFile
        path: Theme.hypr + "/blur.conf"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
    }
    readonly property bool blurOn: !/^decoration:blur:enabled\s*=\s*(false|0)/m.test(blurFile.text() || "")

    // ── wallpaper ────────────────────────────────────────────────────────────
    FileView {
        id: wallFile
        path: Theme.hypr + "/wallpaper"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
    }
    readonly property string wall: (wallFile.text() || "").trim()
    readonly property bool wallIsImage: /\.(png|jpe?g|webp|bmp)$/i.test(wall)

    SettingsCard {
        title: "Wallpaper"
        icon: "\u{f02e9}"
        SettingsRow {
            icon: "\u{f02e9}"
            title: "Desktop wallpaper"
            subtitle: page.wall ? page.wall.split("/").pop() + (page.wallIsImage ? "" : "  ·  live (video)") : "—"
            keywords: "background picture video"
            Rectangle {
                visible: page.wallIsImage
                width: 96; height: 54; radius: 8
                clip: true
                color: Theme.surface0
                anchors.verticalCenter: parent.verticalCenter
                Image {
                    anchors.fill: parent
                    source: page.wallIsImage ? "file://" + page.wall : ""
                    sourceSize.width: 192
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }
            }
            IconBtn {
                anchors.verticalCenter: parent.verticalCenter
                text: "Choose…"
                icon: "\u{f0770}"
                onClicked: { SettingsState.closeRequested(); Theme.exec("~/.local/bin/qs ipc call wallpicker toggle desktop"); }
            }
        }
        SettingsRow {
            icon: "\u{f033e}"
            title: "Lock screen image"
            subtitle: "What hyprlock shows (SUPER+SHIFT+W)"
            keywords: "lockscreen hyprlock"
            last: true
            IconBtn {
                text: "Choose…"
                icon: "\u{f0770}"
                onClicked: { SettingsState.closeRequested(); Theme.exec("~/.local/bin/qs ipc call wallpicker toggle lock"); }
            }
        }
    }

    // ── font ─────────────────────────────────────────────────────────────────
    // hypr/set-font.py: `get` lists the installed choices and what the shell
    // and the apps use now; `set FAMILY --shell|--apps` applies one (the
    // shell follows theme/font-shell live; apps = GTK, Qt/KDE, fontconfig,
    // Hyprland, ghostty, mako, fuzzel, hyprlock, zathura, nwg-bar).
    property var fonts: ({ shell: Theme.font, apps: "", choices: [] })
    property int fontTarget: 0                    // 0 shell, 1 apps & system
    property string fontBusy: ""
    readonly property string fontKeys: "font typeface family adwaita mono iosevka jetbrains geist fira caskaydia cascadia hack ubuntu cantarell noto sans system gtk qt terminal"
    Process {
        id: fontGet
        running: true
        command: ["/usr/bin/python3", Theme.hypr + "/set-font.py", "get"]
        stdout: StdioCollector {
            onStreamFinished: { try { page.fonts = JSON.parse(text); } catch (e) {} }
        }
    }
    Process {
        id: fontSet
        stdout: StdioCollector {
            onStreamFinished: { page.fontBusy = ""; fontGet.running = true; }
        }
    }
    function setFont(fam) {
        if (fontSet.running) return;
        fontBusy = fam;
        fontSet.command = ["/usr/bin/python3", Theme.hypr + "/set-font.py", "set", fam, fontTarget === 0 ? "--shell" : "--apps"];
        fontSet.running = true;
    }

    SettingsCard {
        title: "Font"
        icon: "\u{f06d6}"
        SettingsRow {
            icon: page.fontTarget === 0 ? "\u{f0379}" : "\u{f05b2}"
            title: "Apply to"
            subtitle: page.fontTarget === 0
                ? "Bars, popups and this window — now " + page.fonts.shell
                : "Apps & system — GTK & Qt apps, web pages' default font, Hyprland, terminal, notifications, launcher, lock screen, PDF viewer — now "
                  + page.fonts.apps + ". New windows pick it up."
            keywords: page.fontKeys
            Segmented {
                anchors.verticalCenter: parent.verticalCenter
                width: 330
                height: 32
                options: ["Shell (bars & popups)", "Apps & system"]
                currentIndex: page.fontTarget
                onSelected: i => page.fontTarget = i
            }
        }
        Item {
            visible: SettingsState.query === "" || page.fontKeys.includes(SettingsState.query.toLowerCase())
            width: parent.width
            height: fontGrid.height + 14
            Grid {
                id: fontGrid
                columns: 3
                spacing: 10
                width: parent.width - 28
                x: 14
                Repeater {
                    model: page.fonts.choices
                    delegate: Rectangle {
                        id: fcard
                        required property var modelData
                        readonly property string fam: modelData.family
                        readonly property bool cur: fam === (page.fontTarget === 0 ? page.fonts.shell : page.fonts.apps)
                        width: (fontGrid.width - 2 * 10) / 3
                        height: 76
                        radius: 12
                        color: fma.containsMouse ? Theme.alpha(Theme.surface1, 0.5) : Theme.alpha(Theme.surface0, 0.55)
                        border.width: cur ? 2 : 1
                        border.color: cur ? Theme.accent : Theme.alpha(Theme.surface1, 0.8)
                        Behavior on border.color { ColorAnimation { duration: Theme.fast } }
                        scale: fma.pressed ? 0.97 : 1
                        Behavior on scale { NumberAnimation { duration: 120 } }

                        Text {
                            x: 12
                            y: 9
                            width: parent.width - 24
                            elide: Text.ElideRight
                            text: "Aa Bb 0123 {}"
                            color: fcard.cur ? Theme.accent : Theme.text
                            font.family: fcard.fam
                            font.pixelSize: 20
                            font.weight: Font.Bold
                        }
                        Text {
                            x: 12
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 9
                            width: parent.width - 24 - badges.width
                            elide: Text.ElideRight
                            text: fcard.fam.replace(" Nerd Font", "") + (fcard.modelData.mono ? "" : "  ·  proportional")
                            color: Theme.subtext0
                            font.family: fcard.fam
                            font.pixelSize: 11
                        }
                        // where it's used now
                        Row {
                            id: badges
                            anchors.right: parent.right
                            anchors.rightMargin: 10
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 8
                            spacing: 4
                            Repeater {
                                model: [fcard.fam === page.fonts.shell ? "shell" : "", fcard.fam === page.fonts.apps ? "apps" : ""].filter(x => x)
                                delegate: Rectangle {
                                    required property string modelData
                                    width: bt.implicitWidth + 10
                                    height: 16
                                    radius: 5
                                    color: Theme.alpha(Theme.accent, 0.2)
                                    Text {
                                        id: bt
                                        anchors.centerIn: parent
                                        text: parent.modelData
                                        color: Theme.accent
                                        font.family: Theme.font
                                        font.pixelSize: 9
                                        font.weight: Font.Bold
                                    }
                                }
                            }
                        }
                        Text {
                            visible: page.fontBusy === fcard.fam
                            anchors.right: parent.right
                            anchors.rightMargin: 10
                            y: 10
                            text: "applying…"
                            color: Theme.accent
                            font.family: Theme.font
                            font.pixelSize: 10
                        }
                        MouseArea {
                            id: fma
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: if (!fcard.cur) page.setFont(fcard.fam)
                        }
                    }
                }
            }
        }
        SettingsRow {
            icon: "\u{f02fc}"
            title: "Good to know"
            subtitle: "A proportional font (Adwaita Sans, Ubuntu Sans…) for apps keeps terminals and code on AdwaitaMono. "
                    + "VS Code and Neovim keep their own editor fonts. Fonts come from build/fonts.sh."
            keywords: page.fontKeys
            last: true
        }
    }
}
