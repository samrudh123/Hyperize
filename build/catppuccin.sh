#!/usr/bin/env bash
# The rice's GTK themes and icon theme, neither of which any distro ships:
#
#   ~/.local/share/themes/catppuccin-mocha-<accent>-standard+default
#       catppuccin/gtk v1.0.3 (the last release; the repo is archived), all
#       14 Mocha accents — app-accent.sh switches gtk-theme between them.
#       sha256 pinned below (the old release page publishes none; checked
#       2026-11-30 against the copies the ProBook had been using).
#
#   ~/.local/share/icons/Papirus-Mocha
#       catppuccin/papirus-folders (pinned commit): every Mocha folder icon as
#       real files, on top of the distro's Papirus-Dark (papirus-icon-theme),
#       which it inherits for everything else. Per size, the generic names
#       apps ask for (folder, folder-documents, user-home, …; listed in
#       places/.generics) are symlinks that folder-accent.sh re-points at the
#       accent's colour; aliases from Papirus (desktop -> user-desktop, …)
#       point at the generics. Rebuilt from scratch on every run.
#
# Re-run any time; then the accent is re-applied to the new folders.
source "$(dirname "$0")/common.sh"

THEMES="$PREFIX/share/themes"
ICONS="$PREFIX/share/icons"
GTK_URL=https://github.com/catppuccin/gtk/releases/download/v1.0.3
declare -A GTK_SHA=(
    [blue]=83811051cceb32623fafde411350188046370d73ee7464bb26285cd63c753bdc
    [flamingo]=61504e095a997e6105e71157b29762886e21d38afe8c0031c3174f21e8b0af16
    [green]=c874ae7326a620ecd8f39cf480aa25284f560a9cff7fb5d8804dd856674a0f03
    [lavender]=bce962098f32c676a0170f909b737eed0905d53b6e774f04f152256b5b6dce77
    [maroon]=8f4a3eb6570a10b54f5cceb77e1560012370f5ed172b94b517bd8d7fe17fd0c2
    [mauve]=cbacdac6161f98c315fb86740e21426ef6dda64f0ad69157cf28f3a1dda446fe
    [peach]=d14dd2e61086025464e1aa577f2ff8a3c9a65d0df16ee1af9f4ec66496e5d9b8
    [pink]=b0ef2b72409017a41be02a7588ff68783128ce69d62716c43f3a35f1914650a8
    [red]=44d20c597bc4a9a4fb7bd80baaf246b88089b0ce92eadeedca25c18e08f94e17
    [rosewater]=006c6c48fa33c10c468cd1a9541236be8e09f89b9f0fff15db74d6dcdecaa785
    [sapphire]=67fab5df50b833dc2cfa5283038cfbe2f3eafbb6a533ac123d4d556dfe02820b
    [sky]=0d0a99bbe3931ffd598083cfee7ff429826e6fd18c206f91fad3f6273ad5649b
    [teal]=15aae4c31c3de08c8d2ae4c22c315cfa6f911bab5e5ec79f6779af1b8c93b457
    [yellow]=2be7cf6f460d92af63ee8dcd2794539612487a330d196a5265b2cd32599df643
)
FOLDERS_REF=f83671d17ea67e335b34f8028a7e6d78bca735d7

dl=$(mktemp -d)
trap 'rm -rf "$dl"' EXIT

# ── GTK themes ──────────────────────────────────────────────────────────────
mkdir -p "$THEMES"
for accent in "${!GTK_SHA[@]}"; do
    name="catppuccin-mocha-$accent-standard+default"
    curl -fsL -o "$dl/$name.zip" "$GTK_URL/$name.zip"
    got=$(sha256sum "$dl/$name.zip" | cut -d' ' -f1)
    if [ "$got" != "${GTK_SHA[$accent]}" ]; then
        echo "catppuccin: checksum mismatch for $name.zip ($got)" >&2
        exit 1
    fi
    # the zip also has -hdpi/-xhdpi variants; only the 1x theme is used
    rm -rf "$dl/x" && mkdir "$dl/x"
    unzip -q "$dl/$name.zip" "$name/*" -d "$dl/x"
    rm -rf "$THEMES/$name"
    mv "$dl/x/$name" "$THEMES/$name"
done
echo "catppuccin: ${#GTK_SHA[@]} GTK themes in $THEMES"

# ── Papirus-Mocha ───────────────────────────────────────────────────────────
PAPIRUS=/usr/share/icons/Papirus-Dark
[ -d "$PAPIRUS" ] || { echo "catppuccin: install papirus-icon-theme first" >&2; exit 1; }
checkout https://github.com/catppuccin/papirus-folders.git papirus-folders "$FOLDERS_REF"

out="$dl/Papirus-Mocha"
python3 - "$SRC/papirus-folders/src" "$PAPIRUS" "$out" <<'PY'
import os, shutil, sys
src, papirus, out = sys.argv[1:4]
TAG = "-cat-mocha-blue"          # generics start at blue; folder-accent.sh recolours
for size in sorted(os.listdir(src)):
    sdir = os.path.join(src, size, "places")
    pdir = os.path.join(papirus, size, "places")
    odir = os.path.join(out, size, "places")
    os.makedirs(odir)
    for f in os.listdir(sdir):
        if "-cat-mocha-" in f:
            shutil.copy2(os.path.join(sdir, f), os.path.join(odir, f))
    have = set(os.listdir(odir))
    # a generic per file of the start colour: folder-cat-mocha-blue-X.svg ->
    # folder-X.svg (folder.svg for the bare one); likewise user-…
    gens = {}
    for m in have:
        for pre in ("folder", "user"):
            if m == pre + TAG + ".svg" or m.startswith(pre + TAG + "-"):
                gens[pre + m[len(pre + TAG):]] = m
    for g, m in gens.items():
        os.symlink(m, os.path.join(odir, g))
    # Papirus's aliases whose target is a generic (or another such alias)
    links = {}
    if os.path.isdir(pdir):
        links = {f: os.readlink(os.path.join(pdir, f)) for f in os.listdir(pdir)
                 if os.path.islink(os.path.join(pdir, f))}
    aliases, grew = {}, True
    while grew:
        grew = False
        for f, t in links.items():
            if f not in gens and f not in aliases and (t in gens or t in aliases):
                aliases[f] = t
                grew = True
    for f, t in aliases.items():
        os.symlink(t, os.path.join(odir, f))
    with open(os.path.join(odir, ".generics"), "w") as fh:
        fh.write("".join(g[:-4] + "\n" for g in sorted(gens)))
os.makedirs(os.path.join(out, "16x16"))
os.symlink("../22x22/places", os.path.join(out, "16x16", "places"))
with open(os.path.join(out, ".colour"), "w") as fh:
    fh.write("blue\n")
PY

# set-theme.sh's light mode flips Inherits to Papirus-Light; keep the mode
inherits="Papirus-Dark,breeze-dark,hicolor"
if [ -f "$ICONS/Papirus-Mocha/index.theme" ]; then
    inherits=$(sed -n 's/^Inherits=//p' "$ICONS/Papirus-Mocha/index.theme")
fi
{
    printf '[Icon Theme]\nName=Papirus-Mocha\n'
    printf 'Comment=Papirus-Dark with Catppuccin Mocha folders in the desktop accent (~/.config/hypr/folder-accent.sh)\n'
    printf 'Inherits=%s\nExample=folder\n' "$inherits"
    printf 'Directories=16x16/places,22x22/places,24x24/places,32x32/places,48x48/places,64x64/places\n'
    for s in 16 22 24 32 48; do
        printf '\n[%sx%s/places]\nContext=Places\nSize=%s\nType=Fixed\n' "$s" "$s" "$s"
    done
    printf '\n[64x64/places]\nContext=Places\nSize=64\nType=Scalable\nMinSize=64\nMaxSize=512\n'
} > "$out/index.theme"

mkdir -p "$ICONS"
rm -rf "$ICONS/Papirus-Mocha"
mv "$out" "$ICONS/Papirus-Mocha"
echo "catppuccin: Papirus-Mocha in $ICONS"

# the folders back in the desktop accent (blue until then)
accent=$(cat "$HOME/.config/hypr/theme/accent" 2>/dev/null || true)
if [ "$PREFIX" = "$HOME/.local" ] && [ -n "$accent" ] && [ -x "$HOME/.config/hypr/folder-accent.sh" ]; then
    "$HOME/.config/hypr/folder-accent.sh" "$accent" >/dev/null 2>&1 || true
fi
