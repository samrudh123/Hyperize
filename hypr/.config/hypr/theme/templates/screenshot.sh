#!/bin/bash
# Screenshots — SUPER+SHIFT+S (region), Print (screen), SHIFT+Print (window).
#   screenshot.sh [region | screen | window [ADDRESS]]
#
# Every mode does the same: capture a timestamped PNG, put it on the
# clipboard, then ask with a popup (screenshot-save.py) whether to keep it as
# a file and in which folder — Save… opens the folder picker (yazi), Discard
# deletes it. Until then it is only a temp copy in $XDG_RUNTIME_DIR. (It used
# to land in ~/Pictures/Screenshots unconditionally.)
# The old binds were a bare `grim - | wl-copy`, which worked fine but wrote no
# file and showed nothing, so it was indistinguishable from a dead keybind.
#
# Everything used here lives in /usr/bin. Do not reach for anything in
# ~/.local/bin: keybind children inherit Hyprland's PATH, which omits it.

set -u

DIR="${XDG_RUNTIME_DIR:-/tmp}/screenshots"      # temp until the popup says where
FILE="$DIR/$(date +%Y-%m-%d_%H-%M-%S).png"
MODE="${1:-region}"

notify() { notify-send -a Screenshot "$@"; }

mkdir -p "$DIR" || { notify -u critical "Screenshot failed" "cannot create $DIR"; exit 1; }

case "$MODE" in
region)
    # Catppuccin Mocha selection box: mauve border on a dimmed ground.
    # slurp exits non-zero when cancelled with Escape — that is a normal
    # outcome, not an error, so leave without writing or notifying.
    #
    # Escape goes through the `shotpick` submap (hyprland.conf): Hyprland
    # eats the key there and kills slurp. Left to slurp itself, slurp quits
    # on the PRESS, the keyboard goes back to whatever had it, and that gets
    # the RELEASE — nwg-drawer (SUPER+D) closes on an Escape release, so one
    # Esc closed both. A press Hyprland ate never has its release sent.
    hyprctl dispatch submap shotpick >/dev/null
    trap 'hyprctl dispatch submap reset >/dev/null' EXIT
    GEOM=$(slurp -d -b 1e1e2eaa -c @@ACCENT@@ff -s 00000000 -w 2)
    OK=$?
    hyprctl dispatch submap reset >/dev/null
    trap - EXIT
    [ "$OK" -eq 0 ] || exit 0
    [ -n "$GEOM" ] || exit 0
    grim -g "$GEOM" "$FILE" || { notify -u critical "Screenshot failed" "grim could not capture the region"; exit 1; }
    LABEL="Region captured"
    ;;
screen)
    grim "$FILE" || { notify -u critical "Screenshot failed" "grim could not capture the screen"; exit 1; }
    LABEL="Screen captured"
    ;;
window)
    # `window` = the focused window; `window ADDRESS` = that one (the capture
    # panel's window picker). It is focused first: that brings its workspace
    # on screen and raises it above any floating window over it — grim takes
    # the window's box off the screen, so what is on top is what you get.
    # The pause covers the workspace fade (180 ms) plus a frame.
    ADDR="${2:-}"
    if [ -n "$ADDR" ]; then
        ADDR="0x${ADDR#0x}"
        hyprctl dispatch focuswindow "address:$ADDR" >/dev/null
        sleep 0.3
    fi
    # hyprctl clients/activewindow report the window box; grim wants "X,Y WxH".
    GEOM=$( { if [ -n "$ADDR" ]; then hyprctl clients -j; else hyprctl activewindow -j; fi; } | /usr/bin/python3 -c '
import json, sys
d, want = json.load(sys.stdin), sys.argv[1]
w = next((c for c in (d if isinstance(d, list) else [d])
          if c and c.get("address") and (not want or c["address"] == want)), None)
if not w:
    sys.exit(1)
(x, y), (cx, cy) = w["at"], w["size"]
print(f"{x},{y} {cx}x{cy}")
' "$ADDR") || { notify -u critical "Screenshot failed" "$([ -n "$ADDR" ] && echo "that window is gone" || echo "no active window")"; exit 1; }
    grim -g "$GEOM" "$FILE" || { notify -u critical "Screenshot failed" "grim could not capture the window"; exit 1; }
    LABEL="Window captured"
    ;;
*)
    notify -u critical "Screenshot failed" "unknown mode: $MODE"
    exit 1
    ;;
esac

# Redirect from the file rather than piping grim straight into wl-copy, so the
# saved copy is what actually reached the clipboard.
wl-copy --type image/png < "$FILE"

# grim returns 0 while producing an all-black frame when stale layer surfaces
# are around (see landmine 10 in the notes) — say so rather than silently
# handing over a black rectangle.
if /usr/bin/python3 - "$FILE" <<'EOF'
import sys
from PIL import Image
sys.exit(0 if all(hi == 0 for _, hi in Image.open(sys.argv[1]).convert("RGB").getextrema()) else 1)
EOF
then
    notify -u critical "Screenshot is all black" "Stale layer surfaces? Check: hyprctl layers | grep 'pid: -1'"
    exit 1
fi

# Save it somewhere, or not. The clipboard copy is already done, so whatever
# the answer, the keybind has done its job.
exec /usr/bin/python3 "$HOME/.config/hypr/screenshot-save.py" "$FILE" "$LABEL"
