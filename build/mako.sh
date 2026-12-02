#!/usr/bin/env bash
# mako (notification popups), patched: <br> in a notification body becomes a
# line break instead of making the whole body show as raw markup. KDE Connect
# joins a chat's messages with <br/> (bold sender names with <b>), and Pango —
# which mako renders with — has no <br>. See patches/mako-*-br.patch.
#
# Builds the SAME version as the distro's mako (so its config, man page and
# D-Bus service keep matching) into ~/.local/bin/mako, which Hyprland's PATH
# puts first; the package stays installed underneath. Re-run after the
# distro's mako updates. Arch only: Ubuntu's mako never got these bodies.
#   MAKO_REF=v1.11.0 ./build/mako.sh     pin a tag (default: the installed one)
source "$(dirname "$0")/common.sh"

ver=$(pacman -Q mako 2>/dev/null | awk '{print $2}' | sed 's/-[0-9]*$//')
ref=${MAKO_REF:-v$ver}
[ "$ref" != v ] || { echo "mako: install the mako package first" >&2; exit 1; }
patch="$PATCHES/mako-${ref#v}-br.patch"
[ -f "$patch" ] || patch=$(ls "$PATCHES"/mako-*-br.patch | tail -1)

checkout https://github.com/emersion/mako.git mako "$ref"
cd "$SRC/mako"
git apply "$patch"
meson setup build --prefix="$PREFIX" --buildtype=release -Dman-pages=disabled --wipe >/dev/null 2>&1 \
    || meson setup build --prefix="$PREFIX" --buildtype=release -Dman-pages=disabled
ninja -C build
install -m755 build/mako build/makoctl "$PREFIX/bin/"
echo "mako $ref (patched: <br>) installed in $PREFIX/bin"
