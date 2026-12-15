#!/usr/bin/env bash
# Set this desktop up on an Arch or Ubuntu machine from the Hyperize repo (my
# dotfiles). The distro is read from /etc/os-release.
#
#   ./install.sh                 everything below, in order
#   ./install.sh packages        Arch: pacman -S packages/pacman.txt    (sudo)
#                                Ubuntu: apt install packages/apt.txt
#   ./install.sh build           what the distro doesn't ship, into ~/.local:
#                                both: mpvpaper, file-picker portal, Zen, yazi
#                                plugins, Catppuccin GTK themes + Papirus-Mocha;
#                                Arch: also VS Code, YouTube Music, spicetify,
#                                patched mako (~5 min); Ubuntu: also fonts, yazi,
#                                Quickshell, nwg-drawer (~20 min)
#   ./install.sh copy            copy the configs into ~, seed the per-machine
#                                files (aria2, OBS, spicetify…)
#   ./install.sh system          systemd user units, zsh as login shell,
#                                repo git hooks (Hyprland reload after a pull)
#   ./install.sh theme           icon theme, dark/light, apps in the accent
#   ./install.sh wallpapers      download the wallpapers (wallpapers/fetch.sh)
#
# The configs are COPIED, not linked: your ~/.config is yours, and pulling a
# newer version of the repo changes nothing until you run `copy` again.
# Anything in ~ that a copy would overwrite (and that differs) is moved to
# ~/.dotfiles-backup/<date>/ first. Safe to re-run.
set -euo pipefail

REPO="$(cd "$(dirname "$0")" && pwd)"
BACKUP="$HOME/.dotfiles-backup/$(date +%Y-%m-%d_%H-%M-%S)"

# the config packages: each mirrors $HOME (hypr/.config/hypr/… -> ~/.config/hypr/…)
PACKAGES=(hypr quickshell yazi ghostty mako fuzzel nwg waybar portals bat btop glow fastfetch tmux
          zsh bash git dl-popup aria2 systemd environment applications bin gtk vscode zathura
          vscode-pdf-zathura nvim video-fullscreen zen pipewire mpris-position media-title-sync swayimg)

say() { printf '\n\033[1;34m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m!!\033[0m %s\n' "$*" >&2; }

# arch | ubuntu (Debian-likes count as ubuntu) | unknown
DISTRO=unknown
if [ -r /etc/os-release ]; then
    # shellcheck disable=SC1091
    . /etc/os-release
    case " ${ID:-} ${ID_LIKE:-} " in
        *" arch "*)                 DISTRO=arch ;;
        *" ubuntu "*|*" debian "*)  DISTRO=ubuntu ;;
    esac
fi

# ── packages ────────────────────────────────────────────────────────────────
pkg_list() { grep -v '^\s*#' "$REPO/packages/$1" | tr ' ' '\n' | sed '/^$/d'; }

do_packages() {
    case $DISTRO in
        arch)
            say "pacman packages (packages/pacman.txt)"
            mapfile -t pkgs < <(pkg_list pacman.txt)
            sudo pacman -Syu --needed "${pkgs[@]}" ;;
        ubuntu)
            say "apt packages (packages/apt.txt)"
            mapfile -t pkgs < <(pkg_list apt.txt)
            sudo apt update
            sudo apt install -y "${pkgs[@]}" ;;
        *)  warn "unknown distro (/etc/os-release); install packages/pacman.txt or apt.txt by hand"
            return 1 ;;
    esac
}

# ── builds ──────────────────────────────────────────────────────────────────
# Arch ships Quickshell, yazi, nwg-dock and every font as packages; only the
# rest is built. nwg-drawer is built anyway: the package lacks the right-click
# menu patch (patches/nwg-drawer-*-context-menu.patch), so right-click would
# just pin. yazi.sh then just installs the pinned plugins.
do_build() {
    local builds
    case $DISTRO in
        arch) builds=(yazi mpvpaper termfilechooser nwg zen vscode youtube-music mako spicetify catppuccin zathura) ;;
        *)    builds=(fonts yazi quickshell mpvpaper termfilechooser nwg zen catppuccin) ;;
    esac
    for b in "${builds[@]}"; do
        say "build: $b"
        bash "$REPO/build/$b.sh"
    done
    [ "$DISTRO" = arch ] && link_system_bins
    return 0
}

# Scripts and keybinds call these by their ~/.local/bin path (where the
# Ubuntu builds put them). On Arch the packaged binary lives in /usr/bin:
# link it, unless a local build is already there.
link_system_bins() {
    local b
    mkdir -p "$HOME/.local/bin"
    for b in qs yazi ya nwg-drawer nwg-dock-hyprland; do
        if [ -x "/usr/bin/$b" ] && { [ ! -e "$HOME/.local/bin/$b" ] || [ -L "$HOME/.local/bin/$b" ]; }; then
            ln -sfn "/usr/bin/$b" "$HOME/.local/bin/$b"
        fi
    done
}

# ── copy ────────────────────────────────────────────────────────────────────
COPIED=0 KEPT=0 SAVED=0
# a package's files: what git tracks (no stray backups / caches), else all
pkg_files() {
    if git -C "$REPO" rev-parse --git-dir >/dev/null 2>&1; then
        (cd "$REPO/$1" && git ls-files -z)
    else
        (cd "$REPO/$1" && find . \( -type f -o -type l \) -print0)
    fi
}
copy_pkg() {
    local pkg=$1 rel src dst
    while IFS= read -r -d '' rel; do
        rel=${rel#./}
        src="$REPO/$pkg/$rel"
        dst="$HOME/$rel"
        # already the very same file (e.g. on the machine the repo came from)
        [ "$(readlink -f "$dst" 2>/dev/null)" = "$(readlink -f "$src")" ] && { KEPT=$((KEPT + 1)); continue; }
        if [ -e "$dst" ] || [ -L "$dst" ]; then
            if [ ! -L "$dst" ] && cmp -s "$src" "$dst"; then KEPT=$((KEPT + 1)); continue; fi
            mkdir -p "$BACKUP/$(dirname "$rel")"
            mv "$dst" "$BACKUP/$rel"
            SAVED=$((SAVED + 1))
        fi
        mkdir -p "$(dirname "$dst")"
        cp -P --preserve=mode,timestamps "$src" "$dst"
        COPIED=$((COPIED + 1))
    done < <(pkg_files "$pkg")
}

seed() {    # seed SRC DEST: copy a template once, filling in @HOME@
    local src=$1 dest=$2
    [ -e "$dest" ] && return 0
    mkdir -p "$(dirname "$dest")"
    sed "s#@HOME@#$HOME#g" "$src" > "$dest"
    echo "  seeded ${dest/#$HOME/\~}"
}

do_copy() {
    say "copying configs into ~"
    for p in "${PACKAGES[@]}"; do copy_pkg "$p"; done
    echo "  $COPIED copied, $KEPT already up to date"
    [ "$SAVED" -gt 0 ] && echo "  $SAVED changed files you had were moved to ${BACKUP/#$HOME/\~}"

    say "per-machine files (copied once, never overwritten)"
    # aria2: its RPC secret is generated here, never stored in the repo
    if [ ! -e "$HOME/.config/aria2/aria2.conf" ]; then
        secret="$(python3 -c 'import secrets; print(secrets.token_urlsafe(24))')"
        mkdir -p "$HOME/.config/aria2" "$HOME/.local/state/aria2"
        touch "$HOME/.local/state/aria2/session"
        sed -e "s#@HOME@#$HOME#g" -e "s#@SECRET@#$secret#" "$REPO/extras/aria2/aria2.conf" \
            > "$HOME/.config/aria2/aria2.conf"
        echo "  seeded ~/.config/aria2/aria2.conf (new RPC secret)"
    fi
    seed "$REPO/extras/dl-popup/config.json" "$HOME/.config/dl-popup/config.json"
    # OBS: profile, scene collection, Catppuccin theme — only on a fresh OBS
    if [ ! -d "$HOME/.config/obs-studio/basic" ]; then
        (cd "$REPO/extras/obs" && find . -type f) | while read -r f; do
            seed "$REPO/extras/obs/$f" "$HOME/.config/obs-studio/${f#./}"
        done
    fi
    if [ ! -e "$HOME/.config/spicetify/config-xpui.ini" ]; then
        mkdir -p "$HOME/.config/spicetify"
        cp -r --update=none "$REPO/extras/spicetify/." "$HOME/.config/spicetify/"
        sed -i "s#@HOME@#$HOME#g" "$HOME/.config/spicetify/config-xpui.ini"
        # no backup on a new machine yet (the repo copy names the ProBook's)
        sed -i -E '/^\[Backup\]/,$ s/^(version|with)( *=).*/\1\2/' "$HOME/.config/spicetify/config-xpui.ini"
        # Arch: spotify-launcher keeps Spotify in your home, not /usr/share
        [ "$DISTRO" = arch ] && sed -i -E \
            "s#^(spotify_path +=).*#\1 $HOME/.local/share/spotify-launcher/install/usr/share/spotify/#" \
            "$HOME/.config/spicetify/config-xpui.ini"
        echo "  seeded ~/.config/spicetify"
    fi
    if [ ! -e "$HOME/.gitconfig.local" ]; then
        warn "no ~/.gitconfig.local — create it with your git name/email:"
        echo '    git config --file ~/.gitconfig.local user.name  "Your Name"'
        echo '    git config --file ~/.gitconfig.local user.email "you@example.com"'
    fi
    mkdir -p "$HOME/Videos/Recordings" "$HOME/Pictures/wallpapers"

    # VS Code's zathura-style PDF viewer: packed and installed from its source
    # (settings.json already points *.pdf at it)
    if command -v code >/dev/null && ! code --list-extensions 2>/dev/null | grep -qx local.pdf-zathura; then
        say "VS Code extension: PDF in Zathura"
        sh "$HOME/.config/vscode-pdf-zathura/build.sh" || warn "pdf-zathura extension did not install"
    fi
    # The themed settings.json (set-accent.sh renders it) names the Catppuccin
    # colour + icon themes and feeds them the palette via catppuccin.colorOverrides:
    # without these two marketplace extensions VS Code shows its default theme
    if command -v code >/dev/null; then
        for ext in Catppuccin.catppuccin-vsc Catppuccin.catppuccin-vsc-icons; do
            code --list-extensions 2>/dev/null | grep -qix "$ext" && continue
            say "VS Code extension: $ext"
            code --install-extension "$ext" >/dev/null || warn "$ext did not install"
        done
    fi
    # The browser extensions below: each build.sh packs the xpi, installs it
    # into Zen unsigned (zen-install-xpi — needs Zen's profile, so after
    # zen-import-firefox re-run a build.sh to install it) and registers its
    # native host in ~/.mozilla/native-messaging-hosts, which Zen reads too.
    # ...the PDF viewer's browser twin (same viewer, themed from zathurarc)
    if [ ! -e "$HOME/.mozilla/native-messaging-hosts/pdf_zathura.json" ]; then
        say "Zen extension: PDF in Zathura"
        sh "$HOME/.config/vscode-pdf-zathura/firefox/build.sh" || warn "pdf-zathura browser build failed"
    fi
    # Video fullscreen (only a fullscreened VIDEO is drawn opaque): the Zen
    # xpi, plus a Brave folder to load unpacked (~/.config/video-fullscreen/README.md)
    if [ ! -e "$HOME/.mozilla/native-messaging-hosts/video_fullscreen.json" ]; then
        say "Browser extension: Video fullscreen"
        sh "$HOME/.config/video-fullscreen/build.sh" || warn "video-fullscreen build failed"
    fi
    # dl-popup's extension: hands the browser's downloads to the popup
    if [ ! -e "$HOME/.mozilla/native-messaging-hosts/dl_popup.json" ]; then
        say "Zen extension: dl-popup"
        sh "$HOME/.local/share/dl-popup/build.sh" || warn "dl-popup browser build failed"
    fi
    # YouTube tabs as MPRIS players (the bar's laptop pill + media menu use them)
    if [ ! -e "$HOME/.mozilla/native-messaging-hosts/firefox_tabs.json" ]; then
        say "Zen extension: MPRIS for YouTube tabs"
        sh "$HOME/.local/share/firefox-mpris-position/build.sh" || warn "mpris-position browser build failed"
    fi
}

# ── systemd + shell ─────────────────────────────────────────────────────────
do_system() {
    say "systemd user units"
    # Distro packages may auto-start these as user units; in this setup
    # Hyprland's exec-once owns them
    systemctl --user mask hyprpaper.service hypridle.service mako.service waybar.service || true
    systemctl --user daemon-reload
    if [ "$DISTRO" = arch ]; then
        # polkit agent: hyprpolkitagent's unit (WantedBy graphical-session.target)
        systemctl --user enable hyprpolkitagent.service || warn "hyprpolkitagent not enabled"
        # ssh-agent: gcr's wrapper ($SSH_AUTH_SOCK = %t/gcr/ssh, set in
        # hyprland.lua) keeps key passphrases in the login keyring. That
        # keyring is unlocked at login only with pam_gnome_keyring in
        # /etc/pam.d/greetd (auth + session auto_start; see README)
        systemctl --user disable --now ssh-agent.socket 2>/dev/null || true
        systemctl --user enable --now gcr-ssh-agent.socket || warn "gcr-ssh-agent.socket not enabled"
        # Ubuntu enables bluetooth on install; Arch leaves it off
        systemctl is-enabled -q bluetooth.service ||
            sudo systemctl enable --now bluetooth.service || warn "bluetooth not enabled"
    fi
    systemctl --user enable --now aria2.service || warn "aria2.service did not start"
    systemctl --user enable --now tasks-checkin.timer || true
    systemctl --user enable --now tasks-deadlines.timer || true
    systemctl --user enable --now rice-eq.service || warn "rice-eq.service (equalizer) did not start"
    if [ "$(getent passwd "$USER" | cut -d: -f7)" != "$(command -v zsh)" ]; then
        say "making zsh the login shell"
        chsh -s "$(command -v zsh)" || warn "chsh failed; run: chsh -s $(command -v zsh)"
    fi
    if git -C "$REPO" rev-parse --git-dir >/dev/null 2>&1; then
        say "git hooks (.githooks: reload Hyprland after a pull/checkout changes hypr/)"
        git -C "$REPO" config core.hooksPath .githooks
    fi
}

# ── theme ───────────────────────────────────────────────────────────────────
# What a first login would otherwise leave unset until you pick an accent:
# the icon theme, dark/light, and the apps that follow the accent (GTK3
# theme, folders, KDE colours, Discord, Spotify, YouTube Music …). --force:
# app-accent.sh's "already applied" marker is in the repo, so on a new
# machine it would otherwise skip everything.
do_theme() {
    say "theme: icons, dark/light, the apps in the accent"
    local hypr="$HOME/.config/hypr" accent mode
    accent=$(cat "$hypr/theme/accent" 2>/dev/null || true)
    mode=$(/usr/bin/python3 "$hypr/rice-theme.py" mode "$(cat "$hypr/theme/name" 2>/dev/null)" 2>/dev/null || true)
    if [ -d "$HOME/.local/share/icons/Papirus-Mocha" ]; then
        gsettings set org.gnome.desktop.interface icon-theme 'Papirus-Mocha'
    else
        warn "no Papirus-Mocha icons: run ./install.sh build (build/catppuccin.sh)"
    fi
    if [ "$mode" = light ]; then
        gsettings set org.gnome.desktop.interface color-scheme prefer-light
    else
        gsettings set org.gnome.desktop.interface color-scheme prefer-dark
    fi
    if [ -n "$accent" ]; then
        "$hypr/app-accent.sh" "$accent" --force || warn "app-accent.sh failed"
    fi
}

do_wallpapers() {
    say "wallpapers"
    bash "$REPO/wallpapers/fetch.sh"
}

case "${1:-all}" in
    packages)   do_packages ;;
    build)      do_build ;;
    copy)       do_copy ;;
    system)     do_system ;;
    theme)      do_theme ;;
    wallpapers) do_wallpapers ;;
    all)        do_packages; do_build; do_copy; do_system; do_theme; do_wallpapers
                say "done — log out and pick Hyprland at the login screen" ;;
    *)          sed -n '2,24p' "$0"; exit 1 ;;
esac
