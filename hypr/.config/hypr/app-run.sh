#!/bin/sh
# app-run.sh NAME [args…] — start an app however THIS machine has it: the
# distro's package (Ubuntu .deb / Arch package) if installed, else its Flatpak.
# Keybinds, the media menu, the players deck and the scripts use this instead
# of a hard-coded /usr/bin/<app>, so the same command works on both laptops.
#
#   spotify        /usr/bin/spotify (Ubuntu .deb) · /usr/bin/spotify-launcher (Arch) · com.spotify.Client
#   vesktop        /usr/bin/vesktop · dev.vencord.Vesktop
#   youtube-music  /usr/bin/youtube-music (Ubuntu .deb) · ~/.local/bin/youtube-music (Arch, build/youtube-music.sh)
#   zoom           /usr/bin/zoom · us.zoom.Zoom
#   brave          /usr/bin/brave-browser · /usr/bin/brave · com.brave.Browser
#
# The window class stays the same either way (spotify, vesktop, …), so
# focus-or-launch.sh and the window rules don't care which one runs.

app=${1:-}
[ -n "$app" ] && shift
case $app in
    spotify)       native="/usr/bin/spotify /usr/bin/spotify-launcher"; flat=com.spotify.Client ;;
    vesktop)       native="/usr/bin/vesktop";       flat=dev.vencord.Vesktop ;;
    youtube-music) native="/usr/bin/youtube-music $HOME/.local/bin/youtube-music"; flat=com.github.th_ch.youtube_music ;;
    zoom)          native="/usr/bin/zoom";          flat=us.zoom.Zoom ;;
    brave)         native="/usr/bin/brave-browser /usr/bin/brave"; flat=com.brave.Browser ;;
    *) echo "usage: app-run.sh spotify|vesktop|youtube-music|zoom|brave [args…]" >&2; exit 2 ;;
esac

for bin in $native; do
    [ -x "$bin" ] && exec "$bin" "$@"
done
if command -v flatpak >/dev/null && flatpak info "$flat" >/dev/null 2>&1; then
    exec flatpak run "$flat" "$@"
fi
command -v notify-send >/dev/null &&
    notify-send -a "Apps" "$app isn't installed" "Neither ${native%% *} nor the Flatpak $flat was found."
exit 1
