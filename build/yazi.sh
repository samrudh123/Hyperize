#!/usr/bin/env bash
# yazi + ya — the official static release build, into ~/.local/bin.
# If the distro already ships yazi (Arch: /usr/bin/yazi), skip the download
# and only install the plugins pinned in yazi/package.toml.
source "$(dirname "$0")/common.sh"
if [ -x /usr/bin/yazi ] && [ -x /usr/bin/ya ] && [ -z "${YAZI_VERSION:-}" ]; then
    ya=/usr/bin/ya; yazi=/usr/bin/yazi
else
    ver="${YAZI_VERSION:-latest}"
    url="https://github.com/sxyazi/yazi/releases/$([ "$ver" = latest ] && echo latest/download || echo "download/$ver")/yazi-x86_64-unknown-linux-gnu.zip"
    tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
    curl -fsSL -o "$tmp/yazi.zip" "$url"
    unzip -q "$tmp/yazi.zip" -d "$tmp"
    install -m755 "$tmp"/yazi-x86_64-unknown-linux-gnu/{yazi,ya} "$PREFIX/bin/"
    ya=$PREFIX/bin/ya; yazi=$PREFIX/bin/yazi
fi
"$ya" pkg install >/dev/null 2>&1 || true     # plugins pinned in yazi/package.toml
"$yazi" --version | head -1
