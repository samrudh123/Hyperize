-- swayimg 5.x — image viewer (default app for images), themed with the desktop.
-- (swayimg 4.x — Ubuntu — reads ./config instead; this file is its twin.)
--
-- ⚠ This file is RENDERED by ~/.config/hypr/set-accent.sh from
-- hypr/theme/templates/swayimg-init.lua on every theme (SUPER+SHIFT+T) or
-- accent (SUPER+ALT+C) change. After editing it run
--     ~/.config/hypr/set-accent.sh --resync
-- or the edit is lost on the next change. Colours are Catppuccin Mocha roles
-- written as "rrggbb[aa]" strings (rice-theme.py maps them to the current
-- theme; swayimg wants 0xAARRGGBB numbers, so c() converts) plus the accent
-- token. swayimg applies its defaults (/usr/share/swayimg/example.lua) first;
-- only what differs is here. New windows pick up a new theme; open ones keep
-- theirs, except the recoloured image, which reloads (SIGUSR1).
--
-- `w` (or Ctrl+R) = recolour the image like zathura recolours PDF pages:
-- zathurarc's recolor colours, hue kept. Per window, off at start; while on,
-- every image you browse to is recoloured. Works through ./open + ./shell +
-- ./recolor.py — open images with ./open (the desktop entry does), not with
-- plain `swayimg FILE`, or `w` has nothing to switch.

local function c(hex)                     -- "rrggbb" / "rrggbbaa" -> 0xAARRGGBB
  local a = hex:sub(7, 8)
  return tonumber((a ~= "" and a or "ff") .. hex:sub(1, 6), 16)
end

swayimg.appid = "swayimg"

-- ── text overlay ─────────────────────────────────────────────────────────────
swayimg.text.font = "JetBrainsMono Nerd Font"
swayimg.text.size = 16
swayimg.text.color = c("cdd6f4")
swayimg.text.shadow = c("00000000")
swayimg.text.background = c("11111bcc")
swayimg.text.timeout = 4

-- ── viewer ───────────────────────────────────────────────────────────────────
-- zathura's window colour, so a recoloured image sits on it like a page
swayimg.viewer.set_window_background(c("11111b"))
-- a preloaded / cached neighbour would keep its old colours across a `w`
swayimg.viewer.preload = 0
swayimg.viewer.history = 0
-- no index: the list starts at the file you opened (see ./open), so "1 of N"
-- would be relative to it
swayimg.viewer.text = {
  topleft = {
    "{name}",
    "{format}",
    "{sizehr}",
    "{frame.width}x{frame.height}",
    "{meta.Exif.Photo.DateTimeOriginal}",
    "{meta.Exif.Image.Model}",
  },
  topright = {},                          -- (the defaults merge per corner)
  bottomleft = { "{scale}" },
}

-- ── slideshow ────────────────────────────────────────────────────────────────
swayimg.slideshow.set_window_background(c("11111b"))
swayimg.slideshow.set_image_background(c("11111b"))

-- ── gallery ──────────────────────────────────────────────────────────────────
swayimg.gallery.window_color = c("11111b")
swayimg.gallery.unselected_color = c("181825")
swayimg.gallery.selected_color = c("313244")
swayimg.gallery.border_color = c("@@ACCENT@@")
swayimg.gallery.border_size = 3
swayimg.gallery.padding_size = 8
swayimg.gallery.text = { topleft = { "{name}" }, topright = {} }

-- ── recolour (`w`) ───────────────────────────────────────────────────────────
-- The on/off state is a file named after THIS swayimg's pid in
-- $XDG_RUNTIME_DIR/swayimg-recolor (./shell sees the same pid as $PPID when
-- swayimg runs it for an exec:// image). Lua has no getpid: /proc/self is us.
local STATE = (os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/swayimg-recolor"
local PID
do
  local f = io.open("/proc/self/stat")
  if f then
    PID = (f:read("*l") or ""):match("^(%d+)")
    f:close()
  end
end

local function recolour_on()
  local f = PID and io.open(STATE .. "/" .. PID)
  if f then f:close() return true end
  return false
end

local function toggle_recolour(reload)
  local path = PID and (STATE .. "/" .. PID)
  if recolour_on() then
    os.remove(path)
  else
    local f = path and io.open(path, "w")   -- the dir comes from ./open
    if not f then
      swayimg.text.status = "Recolour: open images with ~/.config/swayimg/open"
      return
    end
    f:close()
  end
  reload()                                -- re-runs the exec:// load through ./shell
  swayimg.text.status = recolour_on() and "Recolour on (w)" or "Recolour off (w)"
end

-- ── keys ─────────────────────────────────────────────────────────────────────
for _, key in ipairs({ "w", "Ctrl+r" }) do
  swayimg.viewer.on_key(key, function() toggle_recolour(swayimg.viewer.reload) end)
  swayimg.gallery.on_key(key, function() toggle_recolour(swayimg.gallery.reload) end)
end
-- fit width / height (4.x had them on w / Shift+w; w is the recolour)
swayimg.viewer.on_key("e", function() swayimg.viewer.set_fix_scale("width") end)
swayimg.viewer.on_key("Shift+e", function() swayimg.viewer.set_fix_scale("height") end)
-- ← → browse the folder (5.x's default pans; drag / scroll still pan),
-- Space next, Home / End first / last
swayimg.viewer.on_key("left", function() swayimg.viewer.open("prev") end)
swayimg.viewer.on_key("right", function() swayimg.viewer.open("next") end)
swayimg.viewer.on_key("space", function() swayimg.viewer.open("next") end)
swayimg.viewer.on_key("home", function() swayimg.viewer.open("first") end)
swayimg.viewer.on_key("end", function() swayimg.viewer.open("last") end)

-- ── live theme ───────────────────────────────────────────────────────────────
-- set-accent.sh sends SIGUSR1 to windows with recolour on after it rewrites
-- zathurarc: reload re-runs recolor.py with the new colours
swayimg.viewer.on_signal("USR1", function() swayimg.viewer.reload() end)
swayimg.slideshow.on_signal("USR1", function() swayimg.slideshow.reload() end)
swayimg.gallery.on_signal("USR1", function() swayimg.gallery.reload() end)
