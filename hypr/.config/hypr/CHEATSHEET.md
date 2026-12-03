# Hyprland Keys — quick reference

SUPER = the Windows key (bottom-left, between Fn and Alt).
Online version: https://claude.ai/artifact/QtvkUqWFVMf9392AwsNaea

## First five minutes

| Keys | Does |
|---|---|
| `SUPER + Return` | Terminal. Your lifeline. |
| `SUPER + D` | App grid — type to search, Enter; Escape closes |
| `SUPER + Q` | Close the focused window |
| `SUPER + 1..0` | Switch workspace |
| `SUPER + A` | Show / hide the app sidebar (left edge) |
| `SUPER + SHIFT + A` | Show / hide the top and bottom bars together (the dock stays as it is). Opening a panel from a keybind brings its bar back |
| `SUPER + SHIFT + E` | Quit Hyprland → login screen (escape hatch) |

## Launching

| Keys | Does |
|---|---|
| `SUPER + Return` | Terminal (Ghostty) |
| `SUPER + D` | App grid — icons, search, right-click to pin (nwg-drawer) |
| `SUPER + B` | Zen (default browser) |
| `SUPER + SHIFT + B` | Firefox |
| `SUPER + SHIFT + C` | VS Code |
| `SUPER + SHIFT + M` | Spotify (focus if open, else launch) |
| `SUPER + SHIFT + D` | Discord via Vesktop (focus if open, else launch) |
| `SUPER + O` | OBS Studio (focus if open, else launch) |
| `SUPER + SHIFT + O` | Kdenlive (focus if open, else launch) |
| `SUPER + M` | Players deck (also the ⌃ on the bottom bar) — two columns, **this laptop** and **phone**, each with its own play / skip / seek / pause-all, the side's other players, and Spotify / YouTube / YT Music launchers. Sits bottom-left; click a column (not a button) for that side's music panel (equalizer, lyrics) |
| `SUPER + I` | **Settings** (Appearance › Font: pick the shell font and the apps & system font separately) — keybindings (Hyprland + Neovim, click ✎ and press the new combo), display, appearance, sound, network, KDE Connect, Tailscale, notifications, power, about |
| `SUPER + N` | Notifications panel (System / Phone, DND, clear) |
| ⤷ pill clicks | every pill's left / right / middle click and scroll is set in **Settings › Pills** (SUPER+I); the rows below are the defaults |
| ⤷ top-bar pills | audio click = audio panel (the mixer is a button in it), right-click = mute · network / Bluetooth click = Wi-Fi / Bluetooth panel · bell = notifications |
| ⤷ downloads pill (bottom; a dim ⬇ when idle) | click: downloads panel — progress, speed, time left; pause / resume / retry / open / folder / copy URL / remove (click twice); Downloading · Finished tabs. Right-click: pause / resume all |
| ⤷ display pill (top, with an external screen) | click: displays panel — duplicate ⇄ extend, external screen left / right / above / below, each monitor's mode |
| ⤷ window pill (top, next to the title) | click: float · right-click: window panel (float, pin, maximise / fullscreen, move to workspace, close — click twice) · middle: fullscreen |
| ⤷ CPU / RAM / temp pills | click: panel — per-core bars + top processes by CPU · programs by memory (PSS, grouped) · every sensor, hottest outlined. Right-click: btop |
| ⤷ battery pill | click: panel — charge, time left, draw, health, cycles, power mode |
| `SUPER + .` | Keyboard mode: opens the sound panel with its first control focused (again: close). In any panel: **Tab / Shift+Tab jump section to section** (header buttons → tab bar → list → footer…, back to the control you last used there), **arrows move inside the section** (round in a circle — past the last back to the first; on a slider / tab bar / dropdown ← → adjust it and ↑ ↓ move on; the calendar's days take all four), Enter / Space press, Ctrl+← / Ctrl+→ the neighbouring pill's panel, Ctrl+↑ / Ctrl+↓ the other bar, Esc close |
| ⤷ any panel with tabs | `Ctrl + Tab` / `Ctrl + Shift + Tab` steps through its tabs (tasks, sound, notifications, Wi-Fi, music, Tailscale, clipboard) |
| ⤷ brightness pill | click: brightness panel — orb (scroll ±5 %), slider, 10–100 % picks, night light switch + 4500 / 3500 / 2700 K + Kelvin slider. Right-click: night light on/off · middle: warmer/cooler · scroll: ±5 % |
| ⤷ ⏻ power pill / `SUPER + SHIFT + X` | power panel: Lock · Suspend · Log out · Restart · Power off (the last three: click twice) |
| ⤷ clipboard pill | panel: search, All / Text / Images (Tab), Enter copies, Del removes, Clear all (click twice) |
| ⤷ camera pill | click: capture panel (right-click: region screenshot · middle: start / stop recording) — screenshot region / window / screen, record screen / region / window (+ OBS), sound source |
| ⤷ weather (bottom) / `SUPER + ALT + L` | click: panel — now, 12 hours, 4 days, sunrise / sunset; right-click: change place. ⌖ (top-right) **My location**: follow where the laptop is (**Approximate**, the default: your IP → ipinfo.io, city-level, shown as "approx."; **Precise**: nearby Wi-Fi → BeaconDB first — chosen in **Settings › Network › Location**, which must be on); picking a place stops it |
| ⤷ timer (bottom) / `SUPER + ALT + F` | click: focus panel (right-click: start / pause / resume · middle: stop) — ring countdown, start / pause / +5 / stop, 25·50·90 lengths, pick the task (finished tasks drop off) |
| ⤷ bottom player | **right-click** = music panel: cover, controls, **Equalizer** and synced **Lyrics** |
| `SUPER + ALT + D` | Downloads panel (the bottom bar's downloads pill popup): pause / resume / remove / open, JDownloader |
| `SUPER + ALT + N` | News panel (the bottom bar's news pill) — category ▾ ends in **More**: one grid of every category — the ones in your list highlighted with ✓ — built-in plus extras (Tech, Programming, Linux, Science, Space, Gaming, Movies, Business, Security, Tamil Nadu, Education, Health, Climate, Music, EVs, Long reads) with a few of its sub-categories; **+** adds it to the list, ✓ removes, a click opens it. Every headline shows **FREE** / **LIMITED** (a few free articles a month) / **PAID** (subscribers only) — hover the badge for why. Keyboard: **Tab** jumps section to section (category → Refresh → sub-category chips → headlines → category; Shift+Tab back), arrows step inside a section; on the category ▾, ← → go round the categories (past More back to the first) and the headlines cross-fade |
| `SUPER + ALT + A` | Sound panel (the top bar's volume pill) |
| `SUPER + ALT + W` | Wi-Fi panel (the top bar's network pill) |
| `SUPER + E` | File manager (yazi) — press `q` to quit into that folder |
| `SUPER + ALT + E` | Files (Nautilus) |
| ⤷ in yazi | `Ctrl+T` terminal here · `Ctrl+O` VS Code · `Alt+O` Files · `Alt+G` grid view (thumbnails; `q` back) · `gw` Windows drive · `.` hidden files |
| ⤷ the drive | mounts itself at login. `SUPER+E` and `gw` each mount it if it is not already — no passphrase, as long as it is in your keyring |
| `SUPER + A` | Toggle the app sidebar (left edge) |
| ⤷ the sidebar | a centred strip that floats **over** your windows — it no longer reserves the left edge, so showing it does not resize anything |
| ⤷ on an icon | click focuses (again = next window) · middle-click new window · **drag** a pinned icon to reorder · **right-click**: its windows, new window, pin / unpin, close |
| `SUPER + W` | Pick a desktop wallpaper — carousel with colour filters; also sets the accent to the wallpaper's colour (press again to close) |
| ⤷ in the picker | `←/→` or wheel move (mouse wheel up / two-finger down = next) · `Enter` set · `Tab` next filter · `a` all · `v` videos · `1`–`8` colours · `c` accent follows wallpaper on/off · `/` search · `Esc` close |
| ⤷ `t` in the picker | **transition** for wallpaper changes — `←/→` pick (it plays a preview on the real wallpaper behind the picker), `p` replay, `Enter` done. Circle zoom · From cursor · Iris · Fade · Wipe · Wave · Slide · Zoom · Dissolve · Pixelate · Diamond · Random · Instant |
| `SUPER + SHIFT + W` | Pick a lock screen image — the same carousel and colour filters, plus a "Live screen" card (blur whatever is on screen). Accent-follows starts off here (`c`) |
| Tasks icon (bottom bar) | Click: the tasks panel — **Tasks** (Due soon on top, then Remaining with `sort:` manual ↑↓ › deadline › priority), **Done**, **Log** (today's updates), **History** (past days); tick, priority badge (click to cycle), hover to move / edit (double-click too) / delete, **Undo** in the header; add field takes `!!`, `@fri 5pm`, `@every mon`. Right-click: same, add field focused |
| ⤷ in the panel | Enter adds · tick to finish · double-click or ✎ to edit · ↑↓ reorder · 🗑 delete · `Ctrl+Z` undo · `Ctrl+N` new task · `Ctrl+L` log an update · `Esc` close |
| ⤷ right-click it | quick-add a task without opening the panel |
| ⤷ deadlines | end a task with `@fri 5pm`, `@tomorrow`, `@20/10 9:30am`, `@2h`… (a bare day = end of it, 23:59:59), or the 󰃳 calendar button on a row / next to Add (time: wheel up / touchpad fingers up = +, down = − — 2 hours / 10 minutes per notch, Shift+scroll = 1; +/−, ↑↓ or typing = 1; End of day is the default). Overdue + next 2 days sit in **Due soon** on top; `sort:` on the Remaining header cycles manual › deadline › priority. The pill turns yellow (due within a day) / red (overdue) |
| ⤷ repeating | `@daily` `@weekdays` `@weekly` `@monthly` `@every mon,wed 17:00` `@every 3d` (or Repeat in the calendar picker): ticking one off brings back the next |
| ⤷ priority | `!` `!!` `!!!` as a word in the text, or click the `!` in front of a task (cycles). Keyboard: with a task (or its ✎ / 🗑) selected, `1` `2` `3` set it, `0` clears it, `!` cycles |
| ⤷ reminders | 1 day, 6 h, 3 h, 1 h, 5 min before and when due (last three stay up, even in do-not-disturb). Left-click one: Open tasks · Mark done · Remind in 15 min / 1 hour · Tomorrow 9:00 · `Esc` (anywhere) dismisses them |
| ⤷ clock calendar | click the clock (right-click: time ↔ date): month grid with deadline dots (colour = priority, red = overdue); ‹ › / Today / scroll to page; click a day for its deadlines and to add a task due that day |
| `SUPER + T` | Open / close the tasks panel |
| Timer (bottom bar, centre) | **Focus timer** — click starts 25 min of focus (notifications muted), then a 5 min break (15 after every 4th). Click again pauses / resumes, middle-click stops |
| ⤷ right-click it | pick the task you're on (picking one while idle starts on it), +5 min, finish early, and the length: 25/5, 50/10 or 90/15. Finished sessions go into today's log in `~/notes/daily` |
| Weather (bottom bar, centre) | temperature + sky; hover for feels-like, humidity, wind, UV, rain in the next hours, sunrise/sunset and 4 days. Click refreshes, right-click changes the place |
| Tailscale icon (bottom bar, right) | how many of your machines are online; hover for each one's IP and link. Click: Tailscale panel — Connected switch (or hold the orb 1 s to disconnect), a card per machine with **SSH in**, **Send files…** (Taildrop), **Copy IP**; Exit node tab if one is offered. Middle-click connects / disconnects |
| Drives icon (bottom bar, right) | Only while a **pendrive / SD card / USB disk / disk image** is attached — it **mounts by itself** when plugged in (notification: click to open it in yazi). Hover for free space. Click: drives panel — per drive **Open** and **Eject**, a usage bar and mount / unmount (or unlock, encrypted) per volume, **Disks** (GNOME Disks). Right-click opens it in yazi, middle-click ejects. **Eject before unplugging**: it writes out what is still in memory, unmounts and powers the drive off — "Safe to remove" means unplug. If something still has files open there (yazi or a terminal sitting in it), it says which app; nothing is lost, close it and eject again. Pulled out while mounted → a warning. `qs ipc call drives eject ""` ejects everything |
| Phone icon (bottom bar, right) | Click: phone panel — battery orb, Ring · Ping · Clipboard · Send files · Browse · Notifications tiles, the phone's latest notifications. Middle-click rings |
| Spectrum next to the player | a small visualizer of what the speakers play, shown while a player on this laptop is playing |
| ⤷ the files | `~/notes/tasks.md` (open tasks) and `~/notes/daily/YYYY-MM-DD.md` (one per day). Check-ins pop up at 09:00 / 14:00 / 21:00; click one to open the panel |
| Wi-Fi pill (top bar) | Wi-Fi panel — networks to join / disconnect / forget; hold the big circle 1 s to disconnect. Enterprise networks (eduroam etc.): **Hidden / enterprise** opens the editor |
| Bluetooth pill (top bar) | Bluetooth panel (its own popup) — paired devices, pairing, battery; **Bluetooth settings** in it opens Blueman |
| Panel transparency | Settings (`SUPER + I`) › Appearance › Transparency |
| `SUPER + X` | Lock screen |
| `SUPER + SHIFT + X` | Power menu — Lock / Suspend / Log out / Restart / Power off |
| ⤷ also | the power button, top-right of the bar. Press again or `Escape` to close |
| `SUPER + C` | Pick a colour → clipboard |
| `SUPER + ALT + C` | Accent colour for the whole desktop — previews live, Esc puts it back |
| ⤷ follows it | bar · sidebar · drawer · borders · lock · notifications · fuzzel · yazi · btop · tmux · starship · **VS Code chrome**. Syntax highlighting stays Catppuccin on purpose, in the editor and in `bat`/yazi |
| ⤷ when | bar/borders/notifications are instant; VS Code repaints live; yazi, btop and fuzzel repaint next time you open them |

Settings panels that do NOT work under Hyprland (they drive GNOME Shell/Mutter):
Displays, Appearance, Multitasking, Keyboard Shortcuts. Use `hyprctl monitors`,
`SUPER + W`, and hyprland.conf instead.

## Closing things

`SUPER + Q` closes *windows* only. These are layer-shell surfaces, not windows,
so it does nothing to them:

| Surface | Close with |
|---|---|
| Launcher (fuzzel) | `Escape` |
| Notifications (mako) | click it, or `makoctl dismiss --all` |
| Sidebar | `SUPER + A` |
| Lock screen | type your password |

## Windows

| Keys | Does |
|---|---|
| `SUPER + Q` | Close window (not Alt+F4) |
| `SUPER + SHIFT + T` | Theme picker — Catppuccin Mocha, Tokyo Night, Gruvbox Dark, Nord, Rosé Pine, Everforest, Dracula, Kanagawa, Winter (seasonal: snowfall, snow settling on windows / panels / bottom bar, idle snow-in wiped by the mouse (hold Shift to move without wiping, to draw in it), frost, fairy lights, its own wallpaper — Settings › Appearance › Season; `qs ipc call winter snowin` previews the snow-in); recolours the whole desktop (press again to close); `m` shows each theme's LIGHT flavour (Settings › Appearance › Mode flips the current one) |
| ⤷ in the picker | `←/→` or wheel move · `Enter` apply · `1`–`8` jump · `b` bar style: classic ⇄ floating islands · `Esc` close |
| Brightness pill (top bar) | scroll = brightness · click = 50 % · **right-click = night light** on/off · middle-click = warmer/cooler (4500 → 3500 → 2700 K) |
| Display pill (top bar, only with an external monitor plugged in) | `dup` = duplicated, `ext` = extended. Click: **Duplicate** / **Extend** and which side the external screen sits on (right / left / above / below). Middle-click flips duplicate ↔ extend; `SUPER + SHIFT + P` opens the panel. Both bars show on every screen. A monitor plugged in for the first time is **duplicated**; after that your choice is remembered per monitor and re-applied on replug (`hypr/display-mode.py`) |
| `SUPER + Tab` | Workspace picker — the wallpaper carousel, one card per workspace with windows plus the next empty one, each a miniature of the workspace (press again to close) |
| ⤷ in the picker | `←/→` or wheel move (mouse wheel up / two-finger down = next) · `Enter` go there · `1`–`9` pick that workspace · `m` carry the focused window along (`Shift+Enter` = once) · `/` search window titles / apps · `Esc` close |
| `SUPER + H/J/K/L` | Move focus left/down/up/right (arrows work too) — also into / out of floating popups (screenshot save, tasks, notifications, …) |
| `SUPER + SHIFT + arrows` | Move the window |
| `SUPER + CTRL + arrows` | Resize the window |
| `SUPER + F` | Fullscreen |
| `SUPER + V` | Float this window |
| `SUPER + P` | Phone panel (the bottom bar's phone pill) |
| `SUPER + SHIFT + P` | Displays panel (the display pill; with only the laptop screen, an OSD says so) |
| `SUPER + ALT + P` | CPU panel (the top bar's CPU pill) |
| `SUPER + ALT + T` | Flip the split direction (was `SUPER + T`) |
| `SUPER + drag` | Left button moves, right button resizes |

## Workspaces

| Keys | Does |
|---|---|
| `SUPER + 1..0` | Go to workspace 1–10 |
| `SUPER + SHIFT + 1..0` | Send window to that workspace |
| `SUPER + scroll` | Cycle workspaces: occupied ones, then one empty, then back to 1 |
| `SUPER + SHIFT + scroll` | Transparency of the window under the mouse (70–100%) |
| ⤷ the OSD (top right) | shows the app's default as a mark on the bar; **Make NN% default** saves it for that app — new windows open at it, and its open windows still at the old default follow. Hover keeps the OSD up |
| `SUPER + SHIFT + middle-click` | Reset that window to its app's default (92%, Ghostty 100%, yazi 96% — list in `~/.config/hypr/opacity-defaults.conf`) |
| `SUPER + ALT + B` | Blur on/off — windows, bars, popups, dock (same as Settings › Appearance › Transparency › Blur) |
| 3-finger swipe | Change workspace |
| `SUPER + S` | Toggle scratchpad (floating hidden workspace) |
| `SUPER + ALT + S` | Send window to scratchpad |

## Zen: tiling workspaces

In Zen a *workspace* is one entry of the tab list: a single tab or a split
view (tiles). `~/.config/zen-rice/tiles.uc.js` — restart Zen after editing it.
Starting Zen lands on the workspace you used last, not a new tab.

| Keys | Does |
|---|---|
| `CTRL + T` | New tile (works in a blank workspace too) where the cursor is: splits the tile under it (side by side if wider than tall) on the cursor's half |
| `ALT + N` | The next empty workspace — only one exists; an empty one you leave is closed |
| `ALT + 1..0` | The 1st–10th workspace from the top of the tab list |
| `CTRL + TAB` / `CTRL + SHIFT + TAB` | Next / previous tile of this workspace (wraps; nothing on a lone tab) |
| `ALT + SHIFT + 1..0` | Send the focused tile to that workspace; a number past the last one makes a new workspace at the bottom |
| `ALT` + drag (mouse / touchpad) | Move a tile of a split; drop it where it should go (outline shows the spot), `Esc` cancels |
| links that open a new tab | Become a tile of the page's workspace (a new workspace when it is full) |
| `ALT + TAB` | Workspace picker, in tab-list order, numbered like `ALT + 1..0` (hold ALT + tap TAB, let go = go there; `m` carry, `x` close, `/` search) |
| 3-finger swipe down / up · `ALT + PgUp / PgDn` | One workspace up / down the list, no wrap — swipe down on the top one opens a new tab, swipe up on the bottom one does nothing |
| (animations) | Tiles open, move and close, and workspaces crossfade, with the same animations as Hyprland (from `hyprland.conf`'s `animations {}`, read when Zen starts) |
| mouse over a tile | Focuses it (like Hyprland's focus-follows-mouse); not while typing in the URL bar |
| `ALT + arrows`, `ALT + H/J/K/L` | Focus the tile in that direction |
| `ALT + SHIFT + arrows` | Move the tile that way (like SUPER+SHIFT+arrows) |
| `ALT + CTRL + arrows` | Resize the tile 40 px (→ ↓ grow, ← ↑ shrink) |
| ⤷ arrows only in a split view | on a lone tab `ALT + ←/→` stay back/forward, `CTRL + ALT + ←/→` Zen's space switch |
| `ALT + T` | Flip the focused tile's split (row ↔ column) |
| `CTRL + W` | Close the focused tile; you stay in that workspace. Closing the very last tab closes the window, and the next start is a fresh browser |

## Screenshots & clipboard

| Keys | Does |
|---|---|
| `SUPER + SHIFT + S` | Drag a region → clipboard + file |
| `Print` | Whole screen → clipboard + file |
| `SHIFT + Print` | Active window → clipboard + file |
| `SUPER + R` | Capture panel (the top bar's camera pill): screenshot region / window / screen, record screen / region / window / **audio only** (+ OBS), sound source. **Window** opens a window picker (live pictures, workspace badge; arrows + Enter, Esc back) — `qs ipc call capture window shot\|record` opens it directly |
| `SUPER + SHIFT + V` | Clipboard history (the top bar popup) |

Every capture is put on the clipboard and then a popup asks whether to keep it
and where (Save… → folder picker, starts in the last folder used; Discard /
Esc → gone, still on the clipboard). `Escape` cancels a region selection.

Top bar, left of centre:
- **Camera pill** — click: region screenshot · right-click: menu (screenshots,
  record screen / region / window, sound: desktop / mic / none, open OBS) ·
  middle-click: start recording. While recording it turns red with a timer;
  click to stop. If OBS is open, recording uses OBS (shows "OBS").
  On stop the same save popup asks where the video goes — Save… is focused
  (Enter → folder picker, starts in the last folder a video went to), Play
  previews it, Discard deletes it, Esc keeps it in `~/Videos/Recordings/`
  (OBS: its own folder). **Audio** records sound only (Desktop, or the Microphone if Sound says so) to an .m4a — same save popup, Esc keeps it in `~/Music/Recordings/`. "Recordings folder" and the notification's "Show in
  folder" open yazi in grid view.
- **Clipboard pill** — history with image previews: type to filter, ↑↓, Enter
  copies, Del / right-click removes, "Clear all" (click twice).

Top bar, right: **mic pill** — click mutes, scroll sets the level, right-click
opens the mixer. Red while an app is using the mic; a camera / screen glyph
appears while a camera or the screen is being captured.

## Laptop keys (no SUPER needed)

Volume up/down/mute, mic mute, brightness up/down, media play/next/prev.
Brightness also: scroll on the lightbulb in the top bar; click it for 50%.
Closing the lid locks the screen.

## When things go wrong

| Keys | Does |
|---|---|
| `SUPER + SHIFT + E` | Quit to login screen — pick Ubuntu/GNOME there |
| `CTRL + ALT + F3` | Text console if the screen freezes (`F2` returns) |
| `hyprctl reload` | Re-read the config without logging out |

## Useful commands

| Command | Does |
|---|---|
| `~/.config/hypr/reload.sh` | Apply hyprland.conf edits (add `bar` to restart the bars + dock, `dock`, `mako`, `idle` or `all`) |
| `set-accent.sh <hex>` | Set the accent from a terminal · `--revert` restores the original theme |
| `set-accent.sh --resync` | **Run after editing any themed config** — see that script's header |
| `hyprctl reload` | Apply config edits instantly |
| `hyprctl clients` | List windows + their `class` (for window rules) |
| `hyprctl monitors` | Resolution, refresh rate, scale |
| `pgrep -a swaybg` | Check the wallpaper — swaybg has no IPC, the path is in its command line |
| `Hyprland --verify-config` | Check config for errors before logging out |

## The Windows drive won't mount

It is BitLocker, so it needs the passphrase. Store it once in your login
keyring and every mount after that is automatic:

```bash
secret-tool store --label='BitLocker Windows volume' \
    bitlocker-uuid <uuid>
```

`<uuid>` is the partition's: `lsblk -o NAME,FSTYPE,UUID`, the BitLocker row.
Check it took: `secret-tool lookup bitlocker-uuid <uuid>`

Still asking? Run `~/.config/hypr/mount-windows.sh` in a terminal — that mode
prints why. A failure mentioning *hibernation* means Fast Startup is on in
Windows; turn it off rather than forcing the mount.

Config: `~/.config/hypr/hyprland.conf`
Bars + dock: `~/.config/quickshell/` (Quickshell — saving a file there reloads it live)
Lockscreen: `~/.config/hypr/hyprlock.conf`
