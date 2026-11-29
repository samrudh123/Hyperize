#!/bin/bash
# Background blur (decoration:blur:enabled) — the frosted glass behind
# translucent windows, bars, popups and the dock.
#
#   blur.sh get            the saved choice: on | off
#   blur.sh set on|off     save it (blur.conf for hyprland.conf on 0.53,
#                          blur.lua for hyprland.lua on 0.57 — both are
#                          always written) and apply it now — Settings ›
#                          Appearance › Transparency
#   blur.sh toggle         SUPER+ALT+B
#   blur.sh lowbat on|off  battery-saver.py: entering low battery turns blur
#                          off if it's on (not saved); leaving puts the saved
#                          choice back. A `set` in between wins and stays.
#   blur.sh reapply        on every config load (hyprland.conf `exec`,
#                          hyprland.lua's config.reloaded): the reload
#                          re-reads the saved choice, so keep it off if
#                          low battery had turned it off
#
# With an animated wallpaper the blur is redone every video frame (~1.3 W
# measured 2026-10-31); over a still wallpaper it is cached and nearly free.

HYPR="$HOME/.config/hypr"
PREF="$HYPR/blur.conf"
PREF_LUA="$HYPR/blur.lua"
MARK="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/blur-lowbat"

pref() { grep -qE '^decoration:blur:enabled *= *(false|0)' "$PREF" 2>/dev/null && echo off || echo on; }
POPS="$HYPR/blur-popups.conf"
POPS_LUA="$HYPR/blur-popups.lua"
# Lua config (Hyprland ≥ 0.57)? hyprlua.py asks once per session, cached.
is_lua() { /usr/bin/python3 -I "$HYPR/hyprlua.py" mode >/dev/null 2>&1; }
# The bars' popups (pill panels) are blurred by a layerrule, which Hyprland
# applies even with decoration:blur off — and then to the popup's whole box
# from its first frame (no ignore_alpha), so a frosted rectangle snapped in
# and out around every panel's fade. The rule lives in its own file that
# follows the live state, written only when it changes: on 0.53 rewriting
# the sourced .conf reloads Hyprland by itself (autoreload); 0.57 only
# auto-reloads on hyprland.lua, so a changed .lua gets an explicit reload.
popups() {
    local want want_lua
    if [ "$1" = on ]; then
        want='# blur.sh — blur is ON: the pill panels (the bars'"'"' popups) are frosted too
layerrule {
    name = blur-qs-bar-popups
    match:namespace = ^(qs-bar|qs-bottombar)$
    blur_popups = true
}'
        want_lua='-- blur.sh — blur is ON: the pill panels (the bars'"'"' popups) are frosted too
hl.layer_rule({
    name = "blur-qs-bar-popups",
    match = { namespace = "^(qs-bar|qs-bottombar)$" },
    blur_popups = true,
})'
    else
        want='# blur.sh — blur is OFF: no blur on the pill panels either'
        want_lua='-- blur.sh — blur is OFF: no blur on the pill panels either'
    fi
    [ "$(cat "$POPS" 2>/dev/null)" = "$want" ] || printf '%s\n' "$want" > "$POPS"
    if [ "$(cat "$POPS_LUA" 2>/dev/null)" != "$want_lua" ]; then
        printf '%s\n' "$want_lua" > "$POPS_LUA"
        is_lua && hyprctl reload >/dev/null
    fi
}
apply() {
    # popups first: on 0.57 it may reload, which re-reads the SAVED choice —
    # the live keyword after it is what sticks (lowbat's unsaved "off")
    popups "$1"
    hyprctl keyword decoration:blur:enabled "$([ "$1" = on ] && echo true || echo false)" >/dev/null
}
live() { hyprctl getoption decoration:blur:enabled -j 2>/dev/null | grep -qE '"(int|bool)": *(1|true)' && echo on || echo off; }

save() {
    local v; v=$([ "$1" = on ] && echo true || echo false)
    printf '%s\n' "# blur.sh / Settings › Appearance › Transparency — sourced by hyprland.conf" \
                  "decoration:blur:enabled = $v" > "$PREF"
    printf '%s\n' "-- blur.sh / Settings › Appearance › Transparency — generated, loaded by hyprland.lua" \
                  "hl.config({ decoration = { blur = { enabled = $v } } })" > "$PREF_LUA"
}

case "$1" in
    get) pref ;;
    set)
        case "$2" in on|off) ;; *) echo "usage: $0 set on|off" >&2; exit 2 ;; esac
        save "$2"; rm -f "$MARK"; apply "$2" ;;
    toggle)
        v=$([ "$(pref)" = on ] && echo off || echo on)
        save "$v"; rm -f "$MARK"; apply "$v" ;;
    lowbat)
        if [ "$2" = on ]; then
            [ "$(live)" = on ] && { apply off; touch "$MARK"; }
        elif [ -e "$MARK" ]; then
            rm -f "$MARK"; apply "$(pref)"
        fi ;;
    reapply) if [ -e "$MARK" ]; then apply off; else popups "$(pref)"; fi ;;
    *) echo "usage: $0 get | set on|off | toggle | lowbat on|off | reapply" >&2; exit 2 ;;
esac
exit 0
