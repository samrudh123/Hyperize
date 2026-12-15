#!/usr/bin/env bash
# zathura with single-click links fixed (hypr/patches/zathura-*-single-click
# .patch): in 2026.10.23 a plain click on a link does nothing whatever
# double-click-follow says — the press starts a selection, so the release
# never takes the "single click" branch, and a jittery click over a link's
# text just selects it. Built at the SAME version as the distro's zathura, so
# its plugins (/usr/lib/zathura, e.g. zathura-pdf-poppler) load, and only the
# binary is installed, to ~/.local/opt/zathura. ~/.local/bin/zathura runs it
# while /usr/bin/zathura is the build it was made for (stamp file), else the
# distro one — so after a zathura update run this again (./install.sh build).
source "$(dirname "$0")/common.sh"

sys_ver=$(/usr/bin/zathura --version 2>/dev/null | awk 'NR==1{print $2}')
[ -n "$sys_ver" ] || { echo "zathura.sh: install the distro zathura first" >&2; exit 1; }
ref="${ZATHURA_REF:-$sys_ver}"
checkout https://github.com/pwmt/zathura.git zathura "$ref"

patch_file="$PATCHES/zathura-$ref-single-click.patch"
[ -f "$patch_file" ] || patch_file=$(command ls "$PATCHES"/zathura-*-single-click.patch | sort -V | tail -1)
if ! patch -p1 --dry-run < "$patch_file" >/dev/null; then
    echo "zathura.sh: $(basename "$patch_file") does not apply to $ref — check whether" \
         "upstream fixed single-click links, else port the patch" >&2
    exit 1
fi
patch -p1 < "$patch_file"

# prefix /usr so the plugin and locale dirs compiled in are the distro's
meson setup build --prefix=/usr --libdir=lib --buildtype=release --wipe \
    -Dmanpages=disabled -Dconvert-icon=disabled -Dshell-completions=disabled >/dev/null 2>&1 \
  || meson setup build --prefix=/usr --libdir=lib --buildtype=release \
    -Dmanpages=disabled -Dconvert-icon=disabled -Dshell-completions=disabled
ninja -C build zathura

dest="$PREFIX/opt/zathura"
mkdir -p "$dest"
install -m755 build/zathura "$dest/zathura"
stat -c '%Y %s' /usr/bin/zathura > "$dest/built-for"
echo "zathura $ref (single-click links) → $dest/zathura"
