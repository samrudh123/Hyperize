// Catppuccin Mocha + the live accent, and the few helpers every module uses.
//
// The accent is read from ~/.config/hypr/theme/accent and followed live, so
// set-accent.sh (SUPER+ALT+C) recolours the whole shell without a template.
// Where waybar's CSS said `@mauve` it meant the accent (set-accent.sh rewrote
// that define); here that is `accent`. Real Mocha mauve is `mauve`.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "HyprLua.js" as HyprLua

Singleton {
    id: root

    readonly property string home: Quickshell.env("HOME")
    readonly property string hypr: home + "/.config/hypr"

    // The palette: theme/palette.json (set-theme.sh, SUPER+SHIFT+T), watched, so a
    // theme switch recolours the shell live. Defaults are Catppuccin Mocha.
    readonly property var pal: {
        try { return JSON.parse(paletteFile.text() || "{}"); } catch (e) { return {}; }
    }
    readonly property string themeId: pal.id || "mocha"
    readonly property string themeName: pal.name || "Catppuccin Mocha"
    // Dark (default) or light — a light theme is `<id>-light`, the same roles
    // with light paper and dark ink (Settings › Appearance › Mode,
    // set-theme.sh --mode). Colours need no care; this is for the odd flag.
    readonly property string mode: pal.mode || "dark"
    readonly property bool light: mode === "light"
    readonly property string themeFamily: pal.family || themeId
    // a SEASONAL theme ("winter"; rice-theme.py) — Winter.qml / SeasonState
    // switch the season's effects on from this; "" for the normal themes
    readonly property string season: pal.season || ""
    function role(name, dflt) { return pal[name] || dflt; }

    readonly property color base: role("base", "#1e1e2e")
    readonly property color mantle: role("mantle", "#181825")
    readonly property color crust: role("crust", "#11111b")
    readonly property color surface0: role("surface0", "#313244")
    readonly property color surface1: role("surface1", "#45475a")
    readonly property color surface2: role("surface2", "#585b70")
    readonly property color overlay0: role("overlay0", "#6c7086")
    readonly property color overlay2: role("overlay2", "#9399b2")
    readonly property color overlay1: role("overlay1", "#7f849c")
    readonly property color subtext0: role("subtext0", "#a6adc8")
    readonly property color subtext1: role("subtext1", "#bac2de")
    readonly property color text: role("text", "#cdd6f4")
    readonly property color rosewater: role("rosewater", "#f5e0dc")
    readonly property color flamingo: role("flamingo", "#f2cdcd")
    readonly property color pink: role("pink", "#f5c2e7")
    readonly property color mauve: role("mauve", "#cba6f7")
    readonly property color red: role("red", "#f38ba8")
    readonly property color maroon: role("maroon", "#eba0ac")
    readonly property color peach: role("peach", "#fab387")
    readonly property color yellow: role("yellow", "#f9e2af")
    readonly property color green: role("green", "#a6e3a1")
    readonly property color teal: role("teal", "#94e2d5")
    readonly property color sky: role("sky", "#89dceb")
    readonly property color sapphire: role("sapphire", "#74c7ec")
    readonly property color blue: role("blue", "#89b4fa")
    readonly property color lavender: role("lavender", "#b4befe")
    // YouTube apps: dimmed red on purpose — Mocha red reads as the YT Music
    // pink, brighter reds were too loud (user's choice, see bottom.css).
    readonly property color youtube: "#bf616a"

    readonly property color accent: {
        const hex = accentFile.text().trim();
        return /^[0-9a-fA-F]{6}$/.test(hex) ? "#" + hex : blue;
    }

    // The default MICROPHONE — never a sink. With Bluetooth headphones on
    // A2DP (no usable headset mic) WirePlumber can name the HEADPHONES' sink
    // as default.audio.source (its monitor); muting "the mic" then muted the
    // headphones. Fall back to no source rather than that.
    function micSource(d) { return d && !d.isSink ? d : null; }

    // How solid the big panels are (Settings, and the audio / network /
    // notification / music popups): theme/panel-opacity, a percent written by
    // Settings › Appearance › Transparency, watched like the accent. Hyprland
    // blurs what shows through (layerrules qs-settings / qs-bar popups).
    readonly property real panelOpacity: {
        const n = parseInt(panelOpacityFile.text().trim());
        return isNaN(n) ? 1 : Math.max(0.35, Math.min(1, n / 100));
    }
    function setPanelOpacity(pct) {
        panelOpacityFile.setText(Math.round(Math.max(35, Math.min(100, pct))) + "\n");
    }
    // How many workspaces the top bar always shows (1…N, even when empty;
    // others appear while they exist): theme/workspaces-shown, written by
    // Settings › Appearance › Top bar. Default 7 (waybar's persistent ones).
    readonly property int wsShown: {
        const n = parseInt((wsShownFile.text() || "").trim());
        return isNaN(n) ? 7 : Math.max(1, Math.min(10, n));
    }
    function setWsShown(n) {
        wsShownFile.setText(Math.max(1, Math.min(10, Math.round(n))) + "\n");
    }

    // a panel surface at that opacity (k scales it for layered surfaces)
    function panel(c, k) {
        return alpha(c, Math.min(1, panelOpacity * (k === undefined ? 1 : k)));
    }

    // AdwaitaMono Nerd Font (Iosevka-based) — Serpantinum's face, used for
    // everything; build/fonts.sh installs it. Was JetBrainsMono + IBM Plex Sans.
    // Switchable in Settings › Appearance › Font (hypr/set-font.py writes
    // theme/font-shell; followed live like the accent).
    readonly property string font: (fontShellFile.text() || "").trim() || "AdwaitaMono Nerd Font"
    readonly property string uiFont: font

    // Shared motion: one easing for every hover / state change.
    readonly property int fast: 160
    readonly property int normal: 220

    function alpha(c, a) {
        return Qt.rgba(c.r, c.g, c.b, a);
    }

    // Every Hyprland dispatch from the shell goes through here. Hyprland 0.57's
    // Lua config wants hl.dsp.* expressions, 0.53 the old strings — callers
    // write the old form and HyprLua.js translates on a Lua config.
    // Hyprland.usingLua alone isn't enough: it reads false until Quickshell's
    // Hyprland IPC has finished starting (still false 0.8 s after the first
    // access, 2026-11-29), so the version is also asked once at start-up —
    // the same test as the hyprctl shim (hyprlua.py): ≥ 0.57 = Lua.
    // Until that answer is in (a few ms after Theme is first used), dispatches
    // wait in `pendingDispatch` instead of going out in the wrong dialect.
    property bool hyprLua: false
    property bool hyprModeKnown: false
    property var pendingDispatch: []
    function hyprModeFound(lua) {
        if (root.hyprModeKnown) return;
        root.hyprLua = lua;
        root.hyprModeKnown = true;
        const q = root.pendingDispatch;
        root.pendingDispatch = [];
        for (const c of q) root.sendDispatch(c);
    }
    Process {
        running: true
        command: ["hyprctl", "version", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                let lua = false;
                try {
                    const m = /(\d+)\.(\d+)/.exec(JSON.parse(text).tag || "");
                    lua = !!m && (Number(m[1]) > 0 || Number(m[2]) >= 57);
                } catch (e) {}
                root.hyprModeFound(lua);
            }
        }
        onExited: root.hyprModeFound(Hyprland.usingLua)   // no answer: Quickshell's guess
    }
    function sendDispatch(cmd) {
        if (!(root.hyprLua || Hyprland.usingLua)) {
            Hyprland.dispatch(cmd);
            return;
        }
        try {
            Hyprland.dispatch(HyprLua.translate(cmd));
        } catch (e) {
            console.warn(e.message);
        }
    }
    function dispatch(cmd) {
        if (root.hyprModeKnown || Hyprland.usingLua) root.sendDispatch(cmd);
        else root.pendingDispatch = root.pendingDispatch.concat([cmd]);
    }

    // Run a command the way waybar's on-click did, but through Hyprland so it
    // lands in the session scope, not as a child of quickshell (landmine 12).
    function exec(cmd) {
        dispatch("exec " + cmd);
    }

    // Script text and tooltips are Pango markup (waybar). Text.StyledText
    // knows <b>/<i> and <font>, not <span>/<tt>, wants <br> for line breaks,
    // and collapses runs of spaces — the scripts align with them ("󰄱  4",
    // the tasks tooltip's indents), so those become non-breaking spaces.
    function pango(s) {
        if (!s) return "";
        return s.replace(/ {2,}/g, m => "&nbsp;".repeat(m.length))
                .replace(/<span[^>]*(?:color|foreground)='([^']+)'[^>]*>/g, "<font color='$1'>")
                .replace(/<span[^>]*(?:color|foreground)="([^"]+)"[^>]*>/g, "<font color=\"$1\">")
                .replace(/<\/span>/g, "</font>")
                .replace(/<\/?tt>/g, "")
                .replace(/\n/g, "<br>");
    }

    // Icon → text gap that doesn't depend on the shell font. A Nerd Font
    // icon advances one cell (0.6 em) but its ink is up to 0.92 em wide; in
    // a monospace font the 0.6 em space after it covers that, a proportional
    // font's space (Ubuntu Sans 0.23 em, Noto 0.26 …) doesn't, so the number
    // ran into the icon. The space after an icon (StyledText) becomes an
    // invisible copy of the icon — the icon font's cell, i.e. the very same
    // width the space had in a Nerd monospace font, whatever the font is.
    // Icons: Private Use Area, BMP (U+E000–F8FF) or plane 15 (surrogates).
    function iconGap(s) {
        if (!s) return "";
        return s.replace(/((?:[\uDB80-\uDBBF][\uDC00-\uDFFF])|[-])((?:<\/[a-zA-Z]+>)*)(?: |&nbsp;)/g,
                         "$1$2<font color='#00000000'>$1</font>");
    }

    // Natural scrolling is touchpad-only here (Hyprland natural_scroll), and
    // waybar's "reverse-scrolling" undid it so a swipe up = up, like the wheel.
    // Hyprland does not send wl_pointer.axis_relative_direction, so Qt never
    // sets `inverted`: the touchpad has to be recognised instead. Qt gives a
    // touchpad (axis source "finger") a scroll phase: Qt opens a ScrollBegin
    // only for sources that end with axis_stop (finger / continuous), never
    // for a wheel — qwaylandinputdevice.cpp, isDefinitelyTerminated(). Not
    // pixelDelta: Qt 6.12 (Arch) fills it in for a mouse wheel too, which made
    // the wheel count as a touchpad and scroll the pills backwards.
    // Returns the vertical delta (120 = one wheel notch, up positive).
    function wheelDelta(wheel) {
        const touchpad = wheel.phase !== Qt.NoScrollPhase;
        return wheel.inverted || touchpad ? -wheel.angleDelta.y : wheel.angleDelta.y;
    }

    // A popup's highlight colour = its pill's: the text colour, or the fill
    // for a filled pill (clock, critical temp…). Greys (idle bell, players
    // chevron) would make a "selected" look disabled — those get the accent.
    // (Many pills sit on a translucent surface0 slab: `filled`, but grey.)
    function pillTint(p) {
        if (!p || p.fg === undefined) return accent;
        const grey = c => [text, subtext1, subtext0, overlay2, overlay1, overlay0, surface2, surface1,
                           surface0, base, mantle, crust].some(g => Qt.colorEqual(g, Qt.rgba(c.r, c.g, c.b, 1)));
        if (p.filled && !grey(p.bg)) return Qt.rgba(p.bg.r, p.bg.g, p.bg.b, 1);
        return grey(p.fg) ? accent : p.fg;
    }
    // The highlight colour for a control (Segmented, Slider, Toggle, IconBtn,
    // FocusRing, fields): its PanelPopup's tint, the accent anywhere else.
    // Pass `parent` from a binding; the walk re-runs if the item moves.
    function tintOf(item) {
        for (let x = item; x; x = x.parent)
            if (x.panelTint !== undefined) return x.panelTint;
        return accent;
    }
    // a grey of the palette (not a colour of its own)?
    function isGrey(c) {
        return [text, subtext1, subtext0, overlay2, overlay1, overlay0, surface2, surface1,
                surface0, base, mantle, crust].some(g => Qt.colorEqual(g, Qt.rgba(c.r, c.g, c.b, 1)));
    }
    // IconBtn hover: filled in colour (like the bars' fillHover pills) when
    // an ancestor says `panelFillHover: true` (PlayersColumn), else soft grey
    function fillHoverOf(item) {
        for (let x = item; x; x = x.parent)
            if (x.panelFillHover !== undefined) return x.panelFillHover;
        return false;
    }

    // Bar style: "classic" (edge-to-edge panels) or "islands" (floating
    // rounded groups) — theme/bar-style, toggled with `b` in the theme picker.
    readonly property string barStyle: (barStyleFile.text() || "classic").trim()
    readonly property bool islands: barStyle === "islands"

    FileView {
        id: barStyleFile
        path: root.hypr + "/theme/bar-style"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
    }

    FileView {
        id: paletteFile
        path: root.hypr + "/theme/palette.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
    }

    FileView {
        id: accentFile
        path: root.hypr + "/theme/accent"
        watchChanges: true
        onFileChanged: reload()
    }

    FileView {
        id: panelOpacityFile
        path: root.hypr + "/theme/panel-opacity"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
    }

    FileView {
        id: wsShownFile
        path: root.hypr + "/theme/workspaces-shown"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
    }

    FileView {
        id: fontShellFile
        path: root.hypr + "/theme/font-shell"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
    }
}
