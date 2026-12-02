#!/usr/bin/env bash
# YouTube Music desktop app (th-ch/youtube-music, now pear-devs/pear-desktop)
# — the official Linux x64 tarball into ~/.local/opt/youtube-music, with its
# launcher and desktop entry. For Arch: it is in neither the repos nor
# Flathub (Ubuntu installs the release's .deb instead). Re-run to update.
#   YTM_TAG=v3.12.1 ./build/youtube-music.sh     pin a release (default: latest)
source "$(dirname "$0")/common.sh"

REPO=https://github.com/pear-devs/pear-desktop
if [ -n "${YTM_TAG:-}" ]; then
    tag=$YTM_TAG
else    # the latest release's tag, from the redirect (no API rate limit)
    tag=$(curl -fsI "$REPO/releases/latest" | sed -n 's#^location: .*/tag/\([^/]*\)$#\1#ip' | tr -d '\r')
fi
[ -n "$tag" ] || { echo "youtube-music: could not find the latest release" >&2; exit 1; }
ASSET=youtube-music-${tag#v}.tar.gz

dl=$(mktemp -d)
trap 'rm -rf "$dl"' EXIT
curl -fsL -o "$dl/$ASSET" "$REPO/releases/download/$tag/$ASSET"
# GitHub publishes each asset's sha256 on the release page
want=$(curl -fsL "$REPO/releases/expanded_assets/$tag" | python3 -c '
import re, sys
for li in re.split(r"<li ", sys.stdin.read()):
    if re.search(r"/download/[^/]+/'"$ASSET"'\"", li):
        m = re.search(r"sha256:([0-9a-f]{64})", li)
        print(m.group(1) if m else "")
        break')
got=$(sha256sum "$dl/$ASSET" | cut -d' ' -f1)
if [ -z "$want" ] || [ "$want" != "$got" ]; then
    echo "youtube-music: checksum mismatch for $tag ($got, expected ${want:-nothing})" >&2
    exit 1
fi

OPT="$PREFIX/opt/youtube-music"
mkdir -p "$PREFIX/opt"
rm -rf "$OPT.new"
mkdir "$OPT.new"
tar -xzf "$dl/$ASSET" -C "$OPT.new" --strip-components=1
rm -rf "$OPT"
mv "$OPT.new" "$OPT"
ln -sfn "$OPT/youtube-music" "$PREFIX/bin/youtube-music"

# The tarball has no loose icon; the app's own is inside resources/ on some
# releases — else fall back to the icon theme's.
icon=youtube-music
src=$(find "$OPT/resources" -path '*assets*' -name 'icon*.png' 2>/dev/null | head -1)
if [ -n "$src" ]; then
    install -Dm644 "$src" "$PREFIX/share/icons/hicolor/512x512/apps/youtube-music.png"
else
    icon=youtube
fi

# Absolute path: launchers run desktop entries without ~/.local/bin on PATH.
# StartupWMClass = the app id electron-builder gives it.
cat > "$PREFIX/share/applications/youtube-music.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=YouTube Music
Comment=YouTube Music desktop app
Exec=$OPT/youtube-music %U
Icon=$icon
Terminal=false
StartupWMClass=com.github.th-ch.youtube-music
Categories=AudioVideo;Audio;
EOF
update-desktop-database "$PREFIX/share/applications" 2>/dev/null || true
gtk-update-icon-cache -q "$PREFIX/share/icons/hicolor" 2>/dev/null || true
echo "youtube-music $tag installed in $OPT"
