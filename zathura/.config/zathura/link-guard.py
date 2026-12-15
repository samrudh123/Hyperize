#!/usr/bin/env python3
"""Zathura's external links: straight to Zen, asking first only when one looks
suspicious.

Zathura opens every external link with `xdg-open <link>` found through PATH
(girara_xdg_open_with_working_directory). ~/.local/bin/zathura (Hyperize `bin`
package) starts it with ~/.config/zathura/bin first in PATH, whose `xdg-open`
runs this. zathurarc has `open-link-confirm false`, so zathura's own
"Open external link? [Y/n]" (asked for EVERY link) is off; this asks instead,
for the ones that trip a check below:

  * not a web link (a file or program on this computer, javascript:, smb:, ...)
  * a raw IP address instead of a site name
  * user@site (https://google.com@evil.example really goes to evil.example)
  * look-alike letters (punycode xn-- / non-ASCII site name)
  * a link shortener (hides where it goes)
  * a domain ending scams favour (.zip, .mov, .tk, ...)
  * an unusual port
  * a download of a program or script (.exe, .apk, .sh, ...)
  * a well-known brand in the name that isn't the real site
    (paypal.com.account-check.example)
  * a very long site name / very many sub-domains

mailto: links go to the mail app as before. The question is a fuzzel menu
(Don't open first, so a stray Enter is harmless); zenity if fuzzel is missing.

Test: link-guard.py --check <url>  prints the reasons and opens nothing.
"""
import ipaddress
import json
import os
import re
import shutil
import subprocess
import sys
import time
import urllib.parse

HERE = os.path.dirname(os.path.realpath(__file__))
SHIM = os.path.join(HERE, "bin")

SHORTENERS = {
    "bit.ly", "bitly.com", "tinyurl.com", "t.co", "goo.gl", "ow.ly", "is.gd",
    "buff.ly", "rebrand.ly", "cutt.ly", "shorturl.at", "tiny.cc", "rb.gy",
    "t.ly", "s.id", "v.gd", "shorte.st", "adf.ly", "bl.ink", "lnkd.in",
    "qrco.de", "short.io", "tiny.one", "clck.ru", "u.to", "trib.al",
}
RISKY_TLDS = {
    "zip", "mov", "tk", "ml", "ga", "cf", "gq", "top", "click", "country",
    "kim", "work", "rest", "cam", "su", "loan", "racing", "download", "review",
    "stream", "gdn", "bid", "win", "xin", "icu", "cyou", "sbs", "lat",
}
PROGRAMS = {
    "exe", "msi", "bat", "cmd", "scr", "pif", "vbs", "vbe", "js", "jse",
    "wsf", "ps1", "jar", "apk", "appimage", "sh", "run", "bin", "deb", "rpm",
    "dmg", "pkg", "iso", "img", "lnk", "hta", "cpl", "reg", "desktop",
}
BRANDS = {
    "paypal", "google", "gmail", "microsoft", "outlook", "office365", "live",
    "apple", "icloud", "amazon", "netflix", "facebook", "instagram",
    "whatsapp", "github", "linkedin", "dropbox", "adobe", "steam", "binance",
    "coinbase", "metamask", "sbi", "hdfc", "icici", "axisbank", "paytm",
    "phonepe", "irctc", "aadhaar", "uidai", "incometax", "iitm",
}
CODE_HOSTS = {"github.com", "gitlab.com", "codeberg.org", "bitbucket.org", "sr.ht"}
# second-level labels under a country code: example.co.in, example.ac.in, ...
SECOND_LEVEL = {"co", "com", "ac", "gov", "edu", "org", "net", "nic", "res", "ltd", "plc"}


def registrable(labels):
    """example.co.in / example.com: an approximation without the public
    suffix list (good enough to tell paypal.com from paypal.com.evil.ru)."""
    if len(labels) >= 3 and len(labels[-1]) == 2 and labels[-2] in SECOND_LEVEL:
        return labels[-3:]
    return labels[-2:]


def reasons(link):
    """Why a link looks suspicious; empty = fine."""
    out = []
    try:
        u = urllib.parse.urlsplit(link)
    except ValueError:
        return ["it isn't a valid address"]
    scheme = u.scheme.lower()
    if scheme == "mailto":
        return []
    if scheme not in ("http", "https"):
        if scheme in ("", "file"):
            path = urllib.parse.unquote(u.path) if scheme else link
            return [f"it opens a file on this computer: {path}"]
        return [f"it isn't a web link ({scheme}:)"]

    if "@" in u.netloc:
        out.append("the real site is hidden after an @ (user@site)")
    host = (u.hostname or "").rstrip(".")
    if not host:
        return ["it has no site name"]
    try:
        ipaddress.ip_address(host)
        out.append("it goes to a bare IP address, not a site name")
        return out
    except ValueError:
        pass
    labels = host.lower().split(".")
    if any(lab.startswith("xn--") for lab in labels) or not host.isascii():
        out.append("the site name uses look-alike (non-Latin) letters")
    if host.lower() in SHORTENERS or ".".join(labels[-2:]) in SHORTENERS:
        out.append("a link shortener hides where it really goes")
    if labels[-1] in RISKY_TLDS:
        out.append(f"the .{labels[-1]} ending is common in scam sites")
    try:
        port = u.port
    except ValueError:
        port = -1
    if port is not None and port not in (80, 443):
        out.append(f"it uses an unusual port (:{port})")
    name = urllib.parse.unquote(u.path).rstrip("/").rsplit("/", 1)[-1].lower()
    ext = name.rsplit(".", 1)[-1] if "." in name else ""
    # a code host's page for a file (github.com/…/blob/…/install.sh) is a web page
    code_page = ".".join(labels[-2:]) in CODE_HOSTS and re.search(r"/(blob|tree|src|-/blob)/", u.path)
    if ext in PROGRAMS and not code_page:
        out.append(f"it downloads a program or script (.{ext})")
    reg = registrable(labels)
    for lab in labels[: len(labels) - len(reg)]:
        if lab in BRANDS and lab not in reg[0]:
            out.append(f"it says “{lab}” but the site is really {'.'.join(reg)}")
            break
    if len(labels) >= 6 or len(host) > 60:
        out.append("the site name is unusually long")
    return out


def clean_env():
    """PATH without the xdg-open shim, so nothing launched from here (Zen,
    the real xdg-open) inherits it."""
    shim = os.path.realpath(SHIM)
    parts = [p for p in os.environ.get("PATH", "").split(":")
             if p and os.path.realpath(p) != shim]
    os.environ["PATH"] = ":".join(parts)


def spawn(argv):
    subprocess.Popen(argv, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                     stderr=subprocess.DEVNULL, start_new_session=True)


def hypr(*args):
    try:
        return subprocess.run(["hyprctl", *args], capture_output=True, text=True,
                              timeout=2).stdout
    except (OSError, subprocess.SubprocessError):
        return ""


def zen_windows():
    try:
        return [c for c in json.loads(hypr("clients", "-j") or "[]")
                if c.get("class", "").lower() in ("zen", "zen-browser")]
    except ValueError:
        return []


def open_in_zen(link):
    zen = shutil.which("zen")
    if not zen:                      # no Zen here: the default browser
        real = shutil.which("xdg-open")
        if real:
            spawn([real, link])
        return
    running = zen_windows()
    spawn([zen, link])
    if not running:                  # a fresh Zen window takes the focus itself
        return
    # Zen opens the link in its most recently used window; bring that one up
    # unless Zen did already
    for _ in range(20):
        time.sleep(0.1)
        try:
            if json.loads(hypr("activewindow", "-j") or "{}").get("class", "").lower() in ("zen", "zen-browser"):
                return
        except ValueError:
            pass
    wins = zen_windows()
    if wins:
        best = min(wins, key=lambda c: c.get("focusHistoryID", 1 << 30))
        hypr("dispatch", f"focuswindow address:{best['address']}")


def ask(link, why):
    """True = open it."""
    shown = link if len(link) <= 300 else link[:297] + "…"
    lines = "\n".join(f"• {w}" for w in why)
    if shutil.which("fuzzel"):
        no, yes, copy = "  Don't open", "  Open anyway", "  Copy link"
        mesg = f"This link looks suspicious:\n{lines}\n\n{shown}"
        r = subprocess.run(
            ["fuzzel", "--dmenu", "--lines", "3", "--width", "64",
             "--prompt", "  open link?  ", "--mesg", mesg, "--mesg-mode", "wrap"],
            input=f"{no}\n{yes}\n{copy}\n", capture_output=True, text=True)
        pick = r.stdout.strip()
        if pick == copy and shutil.which("wl-copy"):
            subprocess.run(["wl-copy", "--", link])
            return False
        return pick == yes
    if shutil.which("zenity"):
        r = subprocess.run(["zenity", "--question", "--title", "Suspicious link",
                            "--ok-label", "Open anyway", "--cancel-label", "Don't open",
                            "--text", f"This link looks suspicious:\n{lines}\n\n{shown}"])
        return r.returncode == 0
    return False                     # no way to ask: don't open it


def main():
    args = sys.argv[1:]
    if args[:1] == ["--check"]:
        for link in args[1:]:
            print(link, "→", reasons(link) or "ok")
        return 0
    if not args:
        return 1
    link = args[0]
    clean_env()
    why = reasons(link)
    try:
        scheme = urllib.parse.urlsplit(link).scheme.lower()
    except ValueError:
        scheme = ""
    if why and not ask(link, why):
        return 0
    if scheme in ("http", "https"):
        open_in_zen(link)
    else:                            # mailto:, files, other schemes: the usual app
        real = shutil.which("xdg-open")
        if real:
            spawn([real, link])
    return 0


if __name__ == "__main__":
    sys.exit(main())
