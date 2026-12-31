-- ╭──────────────────────────────────────────────────────────────────────────╮
-- │  Hyprland · Catppuccin Mocha                                             │
-- │  Lua config for Hyprland ≥ 0.57 (Arch). Ubuntu's 0.53 reads              │
-- │  hyprland.conf in this same folder; each version ignores the other file. │
-- │  Tuned for: 15.6" 1920x1080 laptop · Intel iGPU (+ NVIDIA, offload only) │
-- ╰──────────────────────────────────────────────────────────────────────────╯
--
-- Check before reloading:  Hyprland --verify-config -c ~/.config/hypr/hyprland.lua
-- The whole file runs again on every `hyprctl reload`.

local HOME = os.getenv("HOME")
-- This file's own folder (~/.config/hypr, or the repo copy under --verify-config -c)
local HYPR = (debug.getinfo(1, "S").source:match("^@(.*/)") or (HOME .. "/.config/hypr/"))

-- Generated pieces (theme.lua, night-light.lua, blur*.lua, keybinds-user.lua):
-- dofile, so each load reads the file fresh. A missing file is skipped; an
-- error inside one still fails the config loudly. Hyprland only auto-reloads
-- on changes to THIS file — scripts that rewrite a piece run `hyprctl reload`.
local function include(name)
    local path = HYPR .. name
    local f = io.open(path, "r")
    if not f then return nil end
    f:close()
    return dofile(path)
end

local theme = include("theme.lua") or {}

-- ─── Monitor ───────────────────────────────────────────────────────────────
-- 1x: 1920x1080 on 15.6" (141 ppi) is the panel's native, comfortable size.
-- Hyprland's own "auto" picks 1.5 here, which wastes a third of the screen.
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })

-- ─── Programs ──────────────────────────────────────────────────────────────
-- Global (not local) so keybinds-user.lua can use them too.
-- Absolute paths, not bare names: Hyprland execs inherit the session's PATH,
-- which does NOT reliably include ~/.local/bin — so a ~/.local/bin symlink
-- that works in a terminal can silently fail from a keybind.
vars = {
    terminal   = "ghostty",
    -- SUPER+D app grid. fuzzel is still used for the --dmenu pickers
    -- (cliphist, wallpaper, lock screen) — nwg-drawer has no dmenu mode.
    menu       = "~/.config/hypr/app-grid.sh",
    -- Zen, matching the xdg default (zen.desktop), on SUPER+B; Firefox is the
    -- secondary on SUPER+SHIFT+B. Zen lives in ~/.local/opt/zen (build/zen.sh)
    -- — the binary itself, not the ~/.local/bin/zen symlink (PATH, above).
    browser    = "~/.local/opt/zen/zen",
    browserAlt = "/usr/bin/firefox",
    -- Microsoft's VS Code (build/vscode.sh), not Code - OSS: Remote-SSH.
    editor     = "~/.local/opt/vscode/bin/code",
    -- Its own window class, so it can have its own opacity (96 %,
    -- opacity-defaults.conf) instead of Ghostty's 100. --class only takes
    -- effect in a separate Ghostty process, hence --gtk-single-instance=false
    -- (same as the file picker and yazi-terminal.sh). yazi-live.sh runs yazi
    -- and reopens it in place when the accent / theme changes.
    fileMgr    = "ghostty --gtk-single-instance=false --class=com.samrudh.yazi -e ~/.config/yazi/yazi-live.sh",
    mainMod    = "SUPER",
}
local mainMod = vars.mainMod
local QS = "~/.local/bin/qs"     -- install.sh links it to /usr/bin/qs on Arch

-- ─── Autostart ─────────────────────────────────────────────────────────────
-- hyprland.start fires once per session (exec-once); config reloads don't.
hl.on("hyprland.start", function()
    local run = hl.exec_cmd
    -- The shell — top bar, bottom bar and the sidebar dock — is Quickshell:
    -- ~/.config/quickshell (start at shell.qml). The dock still reads
    -- ~/.cache/nwg-dock-pinned (bare WINDOW CLASSES), starts hidden (SUPER+A
    -- shows it) and centres itself in the space the two bars leave.
    -- Trash + mounted disks as dock entries, then any custom icons from
    -- dock-icons.conf. The dock re-reads the pinned list as it changes.
    run("~/.config/hypr/dock-places.sh")
    run("~/.config/hypr/dock-icons.sh")
    run("~/.config/hypr/qs-run.sh")            -- = ~/.local/bin/qs, restarted if it crashes
    -- Re-runs dock-places.sh when a volume is mounted or unmounted (the
    -- BitLocker Windows partition is always unlocked AFTER login).
    run("/usr/bin/python3 ~/.config/hypr/mount-watch.py")
    -- Unlock + mount the BitLocker Windows partition at login, from the login
    -- keyring or ~/.config/hypr/.windows-key. Silent no-op if neither exists;
    -- never prompts, so it can't hold up a login (see the script's header).
    run("~/.config/hypr/mount-windows.sh --boot")
    -- swaybg / mpvpaper wallpaper (set-wallpaper.sh), as it was last set.
    run("~/.config/hypr/set-wallpaper.sh --restore")
    -- Pause an animated wallpaper while the CURRENT workspace is fullscreen.
    run("/usr/bin/python3 ~/.config/hypr/wallpaper-fullscreen.py")
    -- Battery at <= 20 % and unplugged: power saver, and the animated
    -- wallpaper also pauses behind tiled windows; above 20 %: balanced again.
    run("/usr/bin/python3 ~/.config/hypr/battery-saver.py")
    -- YouTube Music's fullscreen button -> opaque window (video-fullscreen.py).
    run("/usr/bin/python3 ~/.config/hypr/video-fullscreen.py ytm")
    run("mako")
    run("hypridle")
    run("nm-applet --indicator")
    run("blueman-applet")
    run("wl-paste --watch cliphist store")
    -- Stack/compact the workspaces, like pages of apps on a phone: occupied
    -- workspaces are always 1..N with no gaps. Absolute python3: exec children
    -- may inherit a PATH where `python3` is a venv. --once compacts by hand.
    run("/usr/bin/python3 ~/.config/hypr/workspace-stack.py")
    -- Tags new windows of the apps in opacity-defaults.conf (Ghostty 100, yazi 96…).
    run("~/.config/hypr/opacity-watch.sh")
    -- Kdenlive's main window tiles even though it maps like its floating splash.
    run("~/.config/hypr/kdenlive-tile.sh")
    -- KDE Connect: relays the phone's now-playing as an MPRIS player for the
    -- bottom bar. Its XDG autostart entry is never read under Hyprland.
    run("kdeconnectd")
    -- Reconnect KDE Connect within seconds when either side changes networks
    -- under Tailscale (kdec-netwatch.py) instead of waiting on the phone.
    run("/usr/bin/python3 ~/.config/hypr/kdec-netwatch.py")
    -- Remembers the last Spotify song and where it played, for the players
    -- deck's Resume button — D-Bus only, no Web API.
    run("/usr/bin/python3 ~/.config/hypr/spotify-remote.py record")
    -- Notification history for the bell in the top bar (notif-center.py).
    run("/usr/bin/python3 ~/.config/hypr/notif-log.py")
    -- Bar media controls follow a PLAYING player, not just the last one that changed.
    run("~/.config/hypr/media-prefer-playing.sh")
    -- Bluetooth headphones (multipoint) follow whichever device plays.
    run("/usr/bin/python3 ~/.config/hypr/bt-follow.py")
    -- polkit agent: hyprpolkitagent's systemd user unit (graphical-session.target),
    -- enabled by install.sh — not started here, or there would be two agents.
    -- Screen sharing / OBS need the Hyprland portal. After a log-out + log-in
    -- the portal front-end outlives the old session and keeps talking to the
    -- dead xdph (screen capture shows nothing), so restart both.
    run("sleep 2 && systemctl --user restart xdg-desktop-portal-hyprland && systemctl --user restart xdg-desktop-portal")
    -- Low battery turns blur off without saving; re-apply after every load.
    run("~/.config/hypr/blur.sh reapply")
end)

-- ─── Environment ───────────────────────────────────────────────────────────
-- ~/.local/bin FIRST on PATH for everything Hyprland starts: the hyprctl
-- shim there (bin/ package) translates the scripts' old `dispatch` /
-- `keyword` calls to 0.57's Lua, and qs, yazi, ya, dl-popup… live there too.
-- On Ubuntu GDM's session got it from environment.d/local-bin.conf; greetd
-- doesn't read that, so it's set here (once — the file re-runs on reload).
do
    local path = os.getenv("PATH") or "/usr/local/bin:/usr/bin"
    local mine = HOME .. "/.local/bin"
    if not (":" .. path .. ":"):find(":" .. mine .. ":", 1, true) then
        hl.env("PATH", mine .. ":" .. path)
    end
end
-- ssh-agent: gcr-ssh-agent.socket (gcr-4, enabled by install.sh) listens
-- here — it prompts for a key's passphrase once and keeps it in the login
-- keyring (pam_gnome_keyring unlocks that at login; Seahorse manages it).
-- Ubuntu's is %t/openssh_agent, set by environment.d/ssh-agent.conf — which
-- greetd doesn't read either, hence here.
hl.env("SSH_AUTH_SOCK", (os.getenv("XDG_RUNTIME_DIR") or ("/run/user/" .. (os.getenv("UID") or "1000"))) .. "/gcr/ssh")
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("QT_WAYLAND_DISABLE_WINDOWDECORATION", "1")
-- Qt apps read their colours, Breeze style, icons and fonts from
-- ~/.config/kdeglobals through KDE's platform theme (plasma-integration);
-- kde-theme.sh writes kdeglobals on every accent change. New processes only.
hl.env("QT_QPA_PLATFORMTHEME", "kde")
hl.env("GDK_BACKEND", "wayland,x11")
hl.env("MOZ_ENABLE_WAYLAND", "1")
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")
-- Intel iGPU hardware video acceleration (intel-media-driver)
hl.env("LIBVA_DRIVER_NAME", "iHD")

-- ─── Look & feel ───────────────────────────────────────────────────────────
hl.config({
    general = {
        gaps_in     = 1,
        gaps_out    = 2,
        border_size = 2,
        -- Serpantinum, like the shell's popups: a thin line round a rounded
        -- card — the focused window's in the accent, the rest in the popups'
        -- surface1 outline. Colours: theme.lua (set-accent.sh).
        col = {
            active_border   = theme.active_border or { colors = { "rgba(cba6f7ff)", "rgba(cba6f7aa)" }, angle = 135 },
            inactive_border = theme.inactive_border or "rgba(45475ae6)",
        },
        resize_on_border = true,
        allow_tearing    = false,
        layout           = "dwindle",
    },

    decoration = {
        -- the popups' corner radius (PanelPopup.qml card: 18)
        rounding       = 18,
        rounding_power = 2.4,
        -- Default for every app — except the ones in opacity-defaults.conf
        -- (Ghostty 100, yazi 96…), tagged by opacity-watch.sh. SUPER+SHIFT+Scroll
        -- changes the window under the mouse (opacity.sh, own copy of these).
        active_opacity     = 0.92,
        inactive_opacity   = 0.88,
        -- Fullscreen / maximised windows follow the same transparency; tagged
        -- windows keep their own level via the opacity rules below.
        fullscreen_opacity = 0.92,

        blur = {
            -- the default; blur.lua (loaded further down) holds the real choice
            enabled           = true,
            -- modest blur - the single biggest battery cost in Hyprland
            size              = 4,
            passes            = 2,
            new_optimizations = true,
            xray              = false,
            popups            = true,
            noise             = 0.012,
            contrast          = 1.05,
            brightness        = 0.92,
        },

        -- A soft neutral drop shadow under the card (the accent is the border).
        shadow = {
            enabled        = true,
            range          = 18,
            render_power   = 3,
            offset         = "0 5",
            color          = theme.shadow or "rgba(11111b99)",
            color_inactive = theme.shadow_inactive or "rgba(11111b55)",
        },
    },

    animations = { enabled = true },

    -- (dwindle:pseudotile is gone in 0.57: hl.dsp.window.pseudo() always works)
    dwindle = {
        preserve_split = true,
        smart_split    = false,
    },

    master = { new_status = "master" },

    -- Scroll binds (SUPER+Scroll workspaces, SUPER+SHIFT+Scroll opacity).
    -- With the default 300 ms delay, wheel ticks inside the window are passed
    -- to the app instead of the bind. 0 = every tick is a bind, none leak.
    binds = { scroll_event_delay = 0 },

    misc = {
        -- Hyprland's own text (group bars …) — theme.lua, set by set-font.py
        font_family              = theme.font_family or "JetBrainsMono Nerd Font",
        force_default_wallpaper  = 0,
        disable_hyprland_logo    = true,
        disable_splash_rendering = true,
        vrr                      = 0,
        focus_on_activate        = true,
    },

    -- variable refresh: big battery win when idle (misc:vfr until 0.57)
    debug = { vfr = true },

    -- ─── Input ─────────────────────────────────────────────────────────────
    input = {
        kb_layout    = "us",
        follow_mouse = 1,
        sensitivity  = 0,
        touchpad = {
            natural_scroll       = true,
            tap_to_click         = true,
            disable_while_typing = true,
            scroll_factor        = 0.6,
            clickfinger_behavior = true,
        },
    },

    cursor = {
        inactive_timeout  = 5,
        hide_on_key_press = true,
    },
})

-- fast curves: feel snappy, finish quickly, cost less GPU time
local function bezier(name, x0, y0, x1, y1)
    hl.curve(name, { type = "bezier", points = { { x0, y0 }, { x1, y1 } } })
end
bezier("easeOutQuint",   0.23, 1,    0.32, 1)
bezier("easeInOutCubic", 0.65, 0.05, 0.36, 1)
bezier("linear",         0,    0,    1,    1)
bezier("almostLinear",   0.5,  0.5,  0.75, 1.0)
bezier("quick",          0.15, 0,    0.1,  1)
-- Serpantinum pop: windows scale up from 94 % with a small overshoot and fade
-- in; close fast and plain.
bezier("popOut",         0.34, 1.32, 0.64, 1)
bezier("popIn",          0.32, 0,    0.67, 0)
bezier("easeOutCubic",   0.33, 1,    0.68, 1)

local function anim(leaf, speed, curve, style)
    hl.animation({ leaf = leaf, enabled = true, speed = speed, bezier = curve, style = style })
end
anim("global",        8,   "default")
anim("border",        4,   "easeOutQuint")
anim("windows",       3.5, "easeOutQuint")
anim("windowsIn",     3.8, "popOut",       "popin 94%")
anim("windowsOut",    1.4, "popIn",        "popin 94%")
anim("fadeIn",        2.2, "easeOutCubic")
anim("fadeOut",       1.4, "popIn")
anim("fade",          3,   "quick")
anim("layers",        2.5, "easeOutQuint")
anim("layersIn",      2.5, "easeOutQuint", "fade")
anim("layersOut",     1.5, "linear",       "fade")
anim("workspaces",    1.8, "almostLinear", "fade")
anim("workspacesIn",  1.3, "almostLinear", "fade")
anim("workspacesOut", 1.3, "almostLinear", "fade")

-- ─── Keybinds ──────────────────────────────────────────────────────────────
-- key(mods, key) builds Hyprland's "SUPER + SHIFT + B" form from "SUPER SHIFT".
local function key(mods, k)
    if mods == nil or mods == "" then return k end
    return (mods:gsub("%s+", " + ")) .. " + " .. k
end
local exec = hl.dsp.exec_cmd
-- bind(mods, key, dispatcher, description, options)
local function bind(mods, k, dsp, desc, opts)
    opts = opts or {}
    if desc then opts.description = desc end
    return hl.bind(key(mods, k), dsp, opts)
end
local M  = mainMod
local MS = mainMod .. " SHIFT"
local MA = mainMod .. " ALT"
local MC = mainMod .. " CTRL"

bind(M,  "Return", exec(vars.terminal),   "Terminal")
bind(M,  "D",      exec(vars.menu),       "App launcher")
bind(M,  "B",      exec(vars.browser),    "Zen Browser")
bind(MS, "B",      exec(vars.browserAlt), "Firefox")
-- The Windows volume is BitLocker, so `gw` inside yazi has nowhere to go
-- until something unlocks it: start that in the background (`&` — exec runs
-- through a shell); --ensure never prompts, so the file manager never waits.
bind(M,  "E", exec("~/.config/hypr/mount-windows.sh --ensure & " .. vars.fileMgr), "File manager (yazi)")
bind(MA, "E", exec("nautilus --new-window"), "Files (Nautilus); Alt+O in yazi opens it at the current folder")
-- SHIFT+C, not C: plain SUPER+C is hyprpicker.
bind(MS, "C", exec(vars.editor), "VS Code")
-- Focus the window if it's already open, otherwise launch (focus-or-launch.sh).
bind(MS, "M", exec("~/.config/hypr/focus-or-launch.sh spotify ~/.config/hypr/app-run.sh spotify"), "Spotify")
bind(MS, "D", exec("~/.config/hypr/focus-or-launch.sh vesktop ~/.config/hypr/app-run.sh vesktop"), "Discord (Vesktop)")
bind(M,  "O", exec("~/.config/hypr/focus-or-launch.sh obsproject /usr/bin/obs"), "OBS Studio")
bind(MS, "O", exec("~/.config/hypr/focus-or-launch.sh kdenlive /usr/bin/kdenlive"), "Kdenlive")
bind(M,  "M", exec(QS .. " ipc call players toggle || ~/.config/hypr/media-menu.sh"), "players deck (PlayersPopup: laptop | phone; GTK menu if the shell is down)")
bind(MA, "D", exec(QS .. " ipc call downloads toggle || ~/.local/bin/dl-popup status"), "downloads panel (the bottom bar pill's popup; fuzzel queue if the shell is down)")
bind(MA, "N", exec(QS .. " ipc call news toggle"), "news panel (the bottom bar's news pill)")
bind(MA, "F", exec(QS .. " ipc call bottombar menu focus"), "focus timer panel (the bottom bar's focus pill)")
bind(MA, "L", exec(QS .. " ipc call weather toggle"), "weather panel (the bottom bar's weather pill)")
bind(MA, "A", exec(QS .. ' ipc call panels toggle audio ""'), "sound panel (the top bar's audio pill)")
bind(MA, "W", exec(QS .. " ipc call panels toggle network wifi"), "Wi-Fi panel (the top bar's network pill)")
bind(M,  "R", exec(QS .. " ipc call capture toggle"), "capture panel (the top bar's camera pill: screenshot / record)")
bind(M,  "Q", hl.dsp.window.close(), "Close window")
bind(MS, "E", hl.dsp.exit(), "Exit Hyprland")
bind(M,  "V", hl.dsp.window.float({ action = "toggle" }), "Toggle floating")
bind(M,  "F", hl.dsp.window.fullscreen({ mode = "fullscreen" }), "Fullscreen")
bind(MS, "F", hl.dsp.window.fullscreen({ mode = "maximized" }), "Maximize")
bind(M,  "P", exec(QS .. " ipc call bottombar menu phone"), "phone panel (the bottom bar's phone pill)")
bind(MS, "P", exec(QS .. " ipc call display panel"), "displays panel (the top bar's display pill; OSD with one screen)")
bind(MA, "P", exec(QS .. " ipc call sysinfo toggle cpu"), "CPU panel (the top bar's CPU pill)")
bind(MA, "T", hl.dsp.layout("togglesplit"), "Toggle split")
-- Desktop theme picker (set-theme.sh). `b` in the picker switches the bar
-- style (classic / floating islands).
bind(MS, "T", exec(QS .. " ipc call themepicker toggle"), "pick theme")
bind(M,  "X", exec("hyprlock"), "Lock screen")
-- The power panel under the top bar's ⏻ pill (PowerPopup.qml; toggles).
-- nwg-bar only if the shell isn't running.
bind(MS, "X", exec(QS .. " ipc call power toggle || nwg-bar"), "power menu")
bind(M,  "C", exec("hyprpicker -a"), "pick colour -> clipboard")
-- Theme accent for the whole environment. Previews live as you move the
-- selection; Escape puts back what you started with (set-accent.sh).
bind(MA, "C", exec("/usr/bin/python3 ~/.config/hypr/accent-picker.py"), "pick accent colour")
-- Blur on/off everywhere (blur.sh; same switch as Settings › Appearance).
bind(MA, "B", exec("~/.config/hypr/blur.sh toggle"), "blur on/off")
bind(M,  "T", exec("/usr/bin/python3 ~/.config/hypr/tasks.py toggle"), "tasks panel")
-- Workspace picker: one slanted card per occupied workspace plus the next
-- empty one (WorkspacePicker.qml). Enter goes there, m carries the focused
-- window along. Pressing the key again closes it.
bind(M,  "Tab",    exec(QS .. " ipc call wspicker toggle"), "workspace picker")
bind(M,  "N",      exec(QS .. " ipc call panels toggle notifications system"), "notification centre (NotifPopup; GTK fallback: notif-center.py)")
bind(M,  "period", exec(QS .. " ipc call panels nav start"), "keyboard: open the sound panel (again: close); Tab / arrows / Enter inside, Ctrl+arrows to the other panels")
-- Escape also dismisses task reminders. non_consuming: the key still goes to
-- the focused window, so Escape works everywhere as before.
bind("", "Escape", exec("~/.config/hypr/dismiss-reminders.sh"), "Dismiss task reminders", { non_consuming = true })
bind(M,  "A", exec("~/.config/hypr/dock-toggle.sh"), "show/hide dock")
bind(MS, "A", exec(QS .. " ipc call bars toggle"), "show/hide top + bottom bars (not the dock)")
-- Carousel of slanted cards with colour filters; picking one also sets the
-- accent to its colour (toggle that with `c`). Pressing the key again closes
-- the picker, the other mode's key swaps.
bind(M,  "W", exec(QS .. " ipc call wallpicker toggle desktop"), "pick wallpaper")
-- Lock screen wallpaper is deliberately separate from the desktop one.
bind(MS, "W", exec(QS .. " ipc call wallpicker toggle lock"), "pick lock screen image")
-- Quickshell's GlobalShortcut (SettingsPanel.qml) — no `qs ipc call` process
-- per press; `qs ipc call settings toggle ""` still works from scripts.
bind(M,  "I",     hl.dsp.global("quickshell:settings"), "settings (SettingsPanel; GNOME Settings = right-click the gear)")
bind(M,  "slash", exec("ghostty -e bat --style=plain --paging=always ~/.config/hypr/CHEATSHEET.md"), "keybind cheatsheet")
-- Winter theme: holding Shift lifts the "finger" off the idle snow cover, so
-- the pointer moves without wiping (SeasonState.qml GlobalShortcut snowlift;
-- `global` delivers both key edges). Non-consuming. (hyprland.conf also bound
-- SHIFT+Shift_L/R; 0.57 already gives a bare Shift_L bind the SHIFT mask, so
-- those were exact duplicates there — `hyprctl binds -j`, 2026-11-29.)
bind("", "Shift_L", hl.dsp.global("quickshell:snowlift"), "winter: hold to move over the snow without wiping", { non_consuming = true })
bind("", "Shift_R", hl.dsp.global("quickshell:snowlift"), "winter: hold to move over the snow without wiping", { non_consuming = true })

-- Clipboard history: the top bar's clipboard popup (ClipboardPopup.qml).
bind(MS, "V", exec(QS .. " ipc call clipboard toggle"), "Clipboard history")

-- focus — focus-dir.py is movefocus that also reaches the floating popups;
-- plain movefocus never crosses between tiled and floating windows.
for _, d in ipairs({ { "left", "l" }, { "right", "r" }, { "up", "u" }, { "down", "d" },
                     { "H", "l" }, { "J", "d" }, { "K", "u" }, { "L", "r" } }) do
    bind(M, d[1], exec("~/.config/hypr/focus-dir.py " .. d[2]), "Focus " .. d[2])
end

-- move windows
for _, d in ipairs({ "left", "right", "up", "down" }) do
    bind(MS, d, hl.dsp.window.move({ direction = d }), "Move window " .. d)
end

-- resize (repeats while held)
bind(MC, "left",  hl.dsp.window.resize({ x = -40, y = 0,   relative = true }), "Resize", { repeating = true })
bind(MC, "right", hl.dsp.window.resize({ x = 40,  y = 0,   relative = true }), "Resize", { repeating = true })
bind(MC, "up",    hl.dsp.window.resize({ x = 0,   y = -40, relative = true }), "Resize", { repeating = true })
bind(MC, "down",  hl.dsp.window.resize({ x = 0,   y = 40,  relative = true }), "Resize", { repeating = true })

-- workspaces
for i = 1, 10 do
    bind(M, tostring(i % 10), hl.dsp.focus({ workspace = i }), "Workspace " .. i)
end

for i = 1, 10 do
    bind(MS, tostring(i % 10), hl.dsp.window.move({ workspace = i }), "Move window to workspace " .. i)
end

-- scratchpad
bind(M,  "S", hl.dsp.workspace.toggle_special("magic"), "Scratchpad")
bind(MA, "S", hl.dsp.window.move({ workspace = "special:magic" }), "Move window to scratchpad")

-- cycle workspaces with the scroll wheel: the occupied ones, then one empty
-- workspace after the last, then back to 1 (workspace-scroll.sh).
-- (mouse_down fires on wheel UP — see the opacity binds below.)
bind(M, "mouse_down", exec("~/.config/hypr/workspace-scroll.sh next"), "Next workspace")
bind(M, "mouse_up",   exec("~/.config/hypr/workspace-scroll.sh prev"), "Previous workspace")

-- Transparency of the window under the mouse (opacity.sh). Scroll up = more
-- solid, down = more see-through, 4% a tick, floor 70%. Middle-click resets.
bind(MS, "mouse_down", exec("~/.config/hypr/opacity.sh up"),    "More opaque")
bind(MS, "mouse_up",   exec("~/.config/hypr/opacity.sh down"),  "More transparent")
bind(MS, "mouse:274",  exec("~/.config/hypr/opacity.sh reset"), "Reset opacity")

-- mouse drag
bind(M, "mouse:272", hl.dsp.window.drag(),   "Move window (drag)",   { mouse = true })
bind(M, "mouse:273", hl.dsp.window.resize(), "Resize window (drag)", { mouse = true })

-- screenshots — all three save to ~/Pictures/Screenshots, copy to the
-- clipboard and raise a notification.
bind(MS,      "S",     exec("~/.config/hypr/screenshot.sh region"), "Screenshot: region")
bind("",      "Print", exec("~/.config/hypr/screenshot.sh screen"), "Screenshot: screen")
bind("SHIFT", "Print", exec("~/.config/hypr/screenshot.sh window"), "Screenshot: window")

-- While a region pick (slurp) is up — screenshot.sh, the recorder's region /
-- window pick in screen-record.py — they switch to this submap: Escape is
-- eaten here and kills slurp, so its key RELEASE never reaches the window
-- that gets the keyboard back (nwg-drawer closes on an Escape release).
-- Other keys still go to slurp; screenshot.sh resets the submap after.
-- One bind doing both steps: 0.57 rejects two binds on the same key.
hl.define_submap("shotpick", function()
    hl.bind("Escape", function()
        hl.exec_cmd("pkill -x slurp")
        hl.dispatch(hl.dsp.submap("reset"))
    end, { description = "Cancel region pick" })
end)

-- ─── Gestures (touchpad) ───────────────────────────────────────────────────
-- 3-finger horizontal swipe: change workspace.
hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })
local function swipe(dir, mods, cmd)
    hl.gesture({ fingers = 3, direction = dir, mods = mods,
                 action = function() hl.exec_cmd(cmd) end })
end
-- SUPER + 3-finger swipe up/down: one workspace per swipe (workspace-scroll.sh).
swipe("up",   mainMod, "~/.config/hypr/workspace-scroll.sh next")
swipe("down", mainMod, "~/.config/hypr/workspace-scroll.sh prev")
-- Plain 3-finger swipe up/down: one step through Zen's tab list (zen-swipe.sh
-- sends Alt+PgUp/PgDn to tiles.uc.js, only while Zen is focused).
swipe("down", nil, "~/.config/hypr/zen-swipe.sh up")
swipe("up",   nil, "~/.config/hypr/zen-swipe.sh down")
-- SUPER+SHIFT + 3-finger swipe up/down: opacity, one step per swipe. Reset =
-- SUPER+SHIFT + 3-finger click (clickfinger_behavior makes it middle).
swipe("up",   mainMod .. " SHIFT", "~/.config/hypr/opacity.sh up")
swipe("down", mainMod .. " SHIFT", "~/.config/hypr/opacity.sh down")

-- ─── Laptop hardware keys ──────────────────────────────────────────────────
local lr = function() return { locked = true, repeating = true } end
bind("", "XF86AudioRaiseVolume",  exec("wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+"), "Volume up",   lr())
bind("", "XF86AudioLowerVolume",  exec("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),        "Volume down", lr())
bind("", "XF86AudioMute",         exec("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),       "Mute",        { locked = true })
bind("", "XF86AudioMicMute",      exec("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),     "Mic mute",    { locked = true })
bind("", "XF86MonBrightnessUp",   exec("~/.config/hypr/brightness.sh up 5"),                "Brightness up",   lr())
bind("", "XF86MonBrightnessDown", exec("~/.config/hypr/brightness.sh down 5"),              "Brightness down", lr())
bind("", "XF86AudioNext",  exec("playerctl next"),       "Next track",  { locked = true })
bind("", "XF86AudioPause", exec("playerctl play-pause"), "Play/pause",  { locked = true })
bind("", "XF86AudioPlay",  exec("playerctl play-pause"), "Play/pause",  { locked = true })
bind("", "XF86AudioPrev",  exec("playerctl previous"),   "Previous track", { locked = true })
-- Lid close: no bind here. logind suspends on lid close and hypridle's
-- before_sleep_cmd locks first (it holds suspend until the lock is up).
-- A lid bind that also ran hyprlock raced it, and re-fired on resume with
-- the lid still shut: each extra hyprlock failed PAM and fed pam_faillock.

-- ─── Window rules ──────────────────────────────────────────────────────────
local rule = hl.window_rule

rule({ name = "suppress-maximize", match = { class = ".*" }, suppress_event = "maximize" })
rule({
    name  = "fix-xwayland-drags",
    match = { class = "^$", title = "^$", xwayland = true, float = true, fullscreen = false, pin = false },
    no_focus = true,
})
rule({ name = "float-system-dialogs",
       match = { class = "^(pavucontrol|blueman-manager|nm-connection-editor|org.gnome.Calculator)$" },
       float = true })
rule({ name = "size-pavucontrol", match = { class = "^(pavucontrol)$" }, size = "800 600" })
-- The wallpaper grid and the accent picker are NORMAL windows, not layer
-- surfaces; their app_id comes from GLib.set_prgname() in the scripts.
rule({ name = "float-wallpaper-grid", match = { class = "^([Ww]allpaper-grid(\\.py)?)$" }, float = true, center = true })
rule({ name = "float-accent-picker",  match = { class = "^([Aa]ccent-picker(\\.py)?)$" },  float = true, center = true })
-- File open/save dialogs are yazi in ghostty (xdg-desktop-portal-termfilechooser,
-- yazi-picker.sh sets this class).
rule({ name = "float-file-picker", match = { class = "^(com\\.samrudh\\.filepicker)$" },
       float = true, size = "1200 720", center = true })
-- The network panel: a dropdown under the bar's Wi-Fi icon. It only opens
-- from a click on that icon, so the cursor IS the icon — centre on it, just
-- below the bar (48, like notif-center).
rule({ name = "float-network-panel", match = { class = "^([Nn]etwork-panel(\\.py)?)$" },
       float = true, size = "420 400", move = "(cursor_x-window_w*0.5) 48" })
-- Tasks panel (tasks.py): just above the bottom bar on the right.
rule({ name = "float-tasks-panel", match = { class = "^([Tt]asks-panel)$" },
       float = true, size = "440 620", move = "(monitor_w-window_w-8) (monitor_h-window_h-52)" })
-- "Save screenshot?" popup after every capture (screenshot-save.py).
rule({ name = "float-screenshot-save", match = { class = "^(screenshot-save)$" }, float = true, center = true })
-- Notification centre (notif-center.py): drops down under the bell, top right.
rule({ name = "float-notif-center", match = { class = "^(notif-center)$" },
       float = true, size = "440 620", move = "(monitor_w-window_w-8) 48" })
-- Media dropdown (media-menu.py): above the bottom bar at the left. x = 82 so
-- the sidebar dock (top layer, x 6–74) doesn't cover it. Height from the window.
rule({ name = "float-media-menu", match = { class = "^(media-menu)$" },
       float = true, move = "82 (monitor_h-window_h-52)" })
-- Kdenlive's welcome screen maps titled exactly "Kdenlive" — so does the
-- main window when opened from it: float both, kdenlive-tile.sh tiles the
-- main one back as soon as it renames itself.
rule({ name = "float-kdenlive-splash", match = { class = "^(org\\.kde\\.kdenlive)$", title = "^(Kdenlive)$" },
       float = true, center = true })
-- Zoom (XWayland, class "zoom"): only the main window and the meeting tile;
-- every popup floats. initial_title, because float is decided once, at map.
rule({ name = "float-zoom-popups",
       match = { class = "^(zoom)$", initial_title = "negative:^(Zoom Workplace|Zoom|Meeting|Zoom Meeting)$" },
       float = true })
-- Ghostty's WINDOW starts at 100% via the "op100" tag that opacity-watch.sh
-- adds, NOT a class rule here (that fought the opNN tag rules and flickered).

-- ─── Layer rules ───────────────────────────────────────────────────────────
local layer = hl.layer_rule
-- xray: blur the WALLPAPER, not the windows under it — the dock floats over
-- windows, and without xray it blurred a dark editor into a flat slab.
layer({ name = "blur-dock",    match = { namespace = "^(nwg-dock)$" }, blur = true, ignore_alpha = 0.3, xray = true })
layer({ name = "blur-qs-dock", match = { namespace = "^(qs-dock)$" },  blur = true, ignore_alpha = 0.3, xray = true })
-- The Quickshell pickers and Settings fade themselves in.
layer({ name = "noanim-qs-pickers",
        match = { namespace = "^(qs-wallpaper-picker|qs-workspace-picker|qs-theme-picker|qs-settings)$" },
        no_anim = true })
-- The winter theme's snow: full-screen click-through layers with their own fades.
layer({ name = "noanim-qs-snow", match = { namespace = "^(qs-snow|qs-snow-cover|qs-newyear|qs-newyear-show)$" }, no_anim = true })
-- The Quickshell bars. Their popups get blur_popups from blur-popups.lua,
-- only while blur is on.
layer({ name = "blur-qs-bars", match = { namespace = "^(qs-bar|qs-bottombar)$" }, blur = true, ignore_alpha = 0.3 })
-- Settings: the dim around the card (alpha 0.38) stays under ignore_alpha.
layer({ name = "blur-qs-settings", match = { namespace = "^(qs-settings)$" }, blur = true, ignore_alpha = 0.45 })
layer({ name = "blur-waybar",   match = { namespace = "^(waybar)$" },     blur = true, ignore_alpha = 0.3 })
-- fuzzel's layer namespace is "launcher", NOT "fuzzel".
layer({ name = "blur-launcher", match = { namespace = "^(launcher)$" },   blur = true, ignore_alpha = 0.3 })
layer({ name = "blur-app-grid", match = { namespace = "^(nwg-drawer)$" }, blur = true, ignore_alpha = 0.3 })
-- nwg-bar sets no namespace: gtk-layer-shell's library default.
layer({ name = "blur-power-bar", match = { namespace = "^(gtk-layer-shell)$" }, blur = true, ignore_alpha = 0.3 })
-- mako: ALL its popups are one layer surface, resized when one comes or goes.
-- Hyprland animated that resize (any style, fade too): for ~200 ms the cards
-- left were drawn stretched over the old stack — popups seemed to overlap
-- after closing one. no_anim: they re-stack at once (no fade in/out either).
layer({ name = "blur-notifications", match = { namespace = "^(notifications)$" }, blur = true, no_anim = true })

-- ─── Generated state ───────────────────────────────────────────────────────
-- Night light (night-light.sh — right-click the brightness pill).
include("night-light.lua")
-- Blur on/off (blur.sh / Settings › Appearance › Transparency), and the bars'
-- popups' blur that follows it. Low battery turns blur off without saving;
-- blur.sh reapply (autostart above, and on every reload) keeps it off.
include("blur.lua")
include("blur-popups.lua")
hl.on("config.reloaded", function() hl.exec_cmd("~/.config/hypr/blur.sh reapply") end)

-- Per-window opacity steps for SUPER+SHIFT+Scroll (opacity.sh): the window is
-- tagged "opNN" and the rule sets active / inactive / fullscreen opacity.
-- Tags, not setprop: setprop values are wiped whenever rules re-evaluate (on
-- every title change). Every even value 70..100; inactive is 4 points lower,
-- floored at 70. After every other opacity rule; only the video rule beats it.
for n = 70, 100, 2 do
    local a = string.format("%.2f", n / 100)
    local i = string.format("%.2f", math.max(70, n - 4) / 100)
    rule({ name = "opacity-" .. n, match = { tag = "op" .. n },
           opacity = a .. " override " .. i .. " override " .. a .. " override" })
end

-- A fullscreened VIDEO is fully opaque; plain fullscreen keeps the window's
-- transparency. video-fullscreen.py tags the window "vidfs" only while the
-- player itself is fullscreen. State 2 only. After the opNN rules so it wins.
rule({ name = "video-fullscreen-opaque", match = { tag = "vidfs", fullscreen_state_internal = 2 },
       opacity = "1.0 override 1.0 override 1.0 override" })

-- Keybinds changed in Settings › Keybindings (settings-keybinds.py): unbind +
-- bind pairs, plus the empty `kbcapture` submap used while recording a combo.
-- LAST, so its unbinds see every bind.
include("keybinds-user.lua")
