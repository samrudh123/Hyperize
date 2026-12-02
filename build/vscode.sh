#!/usr/bin/env bash
# VS Code (Microsoft's build, not Code - OSS: Remote-SSH and the marketplace
# need it) — the official x64 tarball into ~/.local/opt/vscode, `code` on
# PATH, icon and desktop entry. Settings live in ~/.config/Code like the
# .deb/.rpm builds. Re-run to update (the tarball build can't self-update).
#   VSCODE_VERSION=1.148.0 ./build/vscode.sh     pin a release (default: latest)
source "$(dirname "$0")/common.sh"

API=https://update.code.visualstudio.com/api/update/linux-x64/stable
if [ -n "${VSCODE_VERSION:-}" ]; then
    # a pinned version: Microsoft's versioned download URL, no API checksum
    url="https://update.code.visualstudio.com/$VSCODE_VERSION/linux-x64/stable"
    want=""
    ver=$VSCODE_VERSION
else
    meta=$(curl -fsS "$API/latest")
    read -r url want ver < <(python3 -c '
import json, sys
d = json.loads(sys.argv[1])
print(d["url"], d["sha256hash"], d["productVersion"])' "$meta")
fi
[ -n "$url" ] || { echo "vscode: could not find the download" >&2; exit 1; }

dl=$(mktemp -d)
trap 'rm -rf "$dl"' EXIT
curl -fsL -o "$dl/code.tar.gz" "$url"
if [ -n "$want" ]; then
    got=$(sha256sum "$dl/code.tar.gz" | cut -d' ' -f1)
    if [ "$want" != "$got" ]; then
        echo "vscode: checksum mismatch for $ver ($got, expected $want)" >&2
        exit 1
    fi
fi

mkdir -p "$PREFIX/opt" "$PREFIX/share/applications"
rm -rf "$PREFIX/opt/vscode.new"
mkdir "$PREFIX/opt/vscode.new"
tar -xzf "$dl/code.tar.gz" -C "$PREFIX/opt/vscode.new" --strip-components=1
rm -rf "$PREFIX/opt/vscode"
mv "$PREFIX/opt/vscode.new" "$PREFIX/opt/vscode"
ln -sfn "$PREFIX/opt/vscode/bin/code" "$PREFIX/bin/code"

install -Dm644 "$PREFIX/opt/vscode/resources/app/resources/linux/code.png" \
    "$PREFIX/share/icons/hicolor/512x512/apps/vscode.png"

# Absolute path: launchers run desktop entries without ~/.local/bin on PATH.
# StartupWMClass = VS Code's Wayland app id / X11 class.
cat > "$PREFIX/share/applications/code.desktop" <<EOF
[Desktop Entry]
Name=Visual Studio Code
Comment=Code Editing. Redefined.
GenericName=Text Editor
Exec=$PREFIX/opt/vscode/bin/code %F
Icon=vscode
Type=Application
StartupNotify=false
StartupWMClass=Code
Categories=TextEditor;Development;IDE;
MimeType=text/plain;inode/directory;application/x-code-workspace;
Actions=new-empty-window;

[Desktop Action new-empty-window]
Name=New Empty Window
Exec=$PREFIX/opt/vscode/bin/code --new-window %F
EOF
# vscode:// links (Remote/GitHub sign-in callbacks) open the running editor
cat > "$PREFIX/share/applications/code-url-handler.desktop" <<EOF
[Desktop Entry]
Name=Visual Studio Code - URL Handler
Exec=$PREFIX/opt/vscode/bin/code --open-url %U
Icon=vscode
Type=Application
NoDisplay=true
StartupNotify=true
MimeType=x-scheme-handler/vscode;
EOF
update-desktop-database "$PREFIX/share/applications" 2>/dev/null || true
gtk-update-icon-cache -q "$PREFIX/share/icons/hicolor" 2>/dev/null || true
echo "VS Code $ver installed in $PREFIX/opt/vscode"
