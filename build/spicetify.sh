#!/usr/bin/env bash
# spicetify (Spotify theming: the Catppuccin theme + accent, app-accent.sh)
# — the official Linux release binary into ~/.spicetify, where its own
# installer puts it and app-accent.sh looks. Re-run to update.
#   SPICETIFY_TAG=v2.46.7 ./build/spicetify.sh    pin a release (default: latest)
#
# Then, once Spotify has been started at least once (spotify-launcher
# downloads it on first run): spicetify backup apply
source "$(dirname "$0")/common.sh"

REPO=https://github.com/spicetify/cli
if [ -n "${SPICETIFY_TAG:-}" ]; then
    tag=$SPICETIFY_TAG
else    # the latest release's tag, from the redirect (no API rate limit)
    tag=$(curl -fsI "$REPO/releases/latest" | sed -n 's#^location: .*/tag/\([^/]*\)$#\1#ip' | tr -d '\r')
fi
[ -n "$tag" ] || { echo "spicetify: could not find the latest release" >&2; exit 1; }
ASSET=spicetify-${tag#v}-linux-amd64.tar.gz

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
    echo "spicetify: checksum mismatch for $tag ($got, expected ${want:-nothing})" >&2
    exit 1
fi

# ~/.spicetify also holds Themes/Extensions a user may have added: replace
# only the binary and the jsHelper it ships with
mkdir -p "$HOME/.spicetify"
tar -xzf "$dl/$ASSET" -C "$HOME/.spicetify"
chmod +x "$HOME/.spicetify/spicetify"
ln -sfn "$HOME/.spicetify/spicetify" "$PREFIX/bin/spicetify"
echo "spicetify $tag installed in ~/.spicetify"
