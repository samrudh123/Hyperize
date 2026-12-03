#!/usr/bin/python3
"""hyprlua — old hyprctl `dispatch` / `keyword` requests → Hyprland ≥ 0.57 Lua.

Hyprland 0.57 dropped hyprlang: `hyprctl keyword` is gone (now `hyprctl eval
'hl.config(...)'`) and `hyprctl dispatch` takes Lua (`hl.dsp.*`), so a plain
`hyprctl dispatch workspace 1` fails. Ubuntu's 0.53 still wants the old
strings. The scripts keep speaking the old dialect and go through:

  * ~/.local/bin/hyprctl (the shim, bin/ package) → `hyprlua.py hyprctl ARGS…`
    for dispatch / keyword / --batch; everything else goes straight to the
    real hyprctl.
  * Python scripts that talk to .socket.sock themselves:
        from hyprlua import translate_request
        sock.send(translate_request("dispatch focuswindow address:0x…").encode())
  * Debugging:  hyprlua.py print dispatch movetoworkspacesilent 3,address:0x1
                hyprlua.py print keyword decoration:blur:enabled false
  * Shell scripts that must act differently (e.g. `hyprctl reload` after
    rewriting a module hyprland.lua loads — 0.57 only auto-reloads on
    hyprland.lua itself):   if hyprlua.py mode >/dev/null; then …; fi

On 0.53 (hyprlang) everything passes through unchanged. The mode is read
from `hyprctl version -j` once per Hyprland instance and cached in
$XDG_RUNTIME_DIR/hypr/<signature>/hyperize-config-mode; HYPERIZE_HYPR_LUA=1/0
forces it.

Lua 0.57 API notes: ~/zbook-setup/hyperize-port.md (section E) on the ZBook.
"""
import json
import os
import re
import subprocess
import sys

REAL_HYPRCTL = "/usr/bin/hyprctl"


class Untranslatable(ValueError):
    pass


# ── mode ────────────────────────────────────────────────────────────────────
def _version_tuple(tag):
    m = re.search(r"(\d+)\.(\d+)", tag or "")
    return (int(m.group(1)), int(m.group(2))) if m else (0, 0)


_MODE = None     # per-process memo: the version check runs at most once


def is_lua():
    # NB for socket callers: call this (via translate_request) BEFORE opening a
    # .socket.sock connection. On a cold cache it runs `hyprctl version`, and
    # Hyprland won't answer that while it waits on your open connection.
    global _MODE
    if _MODE is None:
        _MODE = _detect_lua()
    return _MODE


def _detect_lua():
    force = os.environ.get("HYPERIZE_HYPR_LUA")
    if force in ("0", "1"):
        return force == "1"
    sig = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE", "")
    run = os.environ.get("XDG_RUNTIME_DIR", f"/run/user/{os.getuid()}")
    cache = os.path.join(run, "hypr", sig, "hyperize-config-mode") if sig else None
    if cache:
        try:
            with open(cache) as f:
                return f.read().strip() == "lua"
        except OSError:
            pass
    try:
        out = subprocess.run([REAL_HYPRCTL, "version", "-j"], capture_output=True,
                             text=True, timeout=3).stdout
        tag = json.loads(out).get("tag", "")
    except (OSError, ValueError, subprocess.SubprocessError):
        return False            # can't tell: speak the old dialect
    lua = _version_tuple(tag) >= (0, 57)
    if cache:
        try:
            with open(cache, "w") as f:
                f.write("lua" if lua else "conf")
        except OSError:
            pass
    return lua


# ── Lua literals ────────────────────────────────────────────────────────────
def q(s):
    """A Lua string literal."""
    s = str(s).replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n")
    return f'"{s}"'


def _num_or_str(v):
    v = v.strip()
    if re.fullmatch(r"-?\d+", v):
        return v
    if re.fullmatch(r"-?\d*\.\d+", v):
        return v
    return q(v)


def table(**fields):
    parts = [f"{k} = {v}" for k, v in fields.items() if v is not None]
    return "{ " + ", ".join(parts) + " }" if parts else ""


def _sel(s):
    """A window selector (address:0x…, class:…, …) or None."""
    s = (s or "").strip()
    return q(s) if s else None


# ── dispatch ────────────────────────────────────────────────────────────────
DIRS = {"l": "l", "r": "r", "u": "u", "d": "d", "left": "l", "right": "r",
        "up": "u", "down": "d", "t": "u", "b": "d"}


def _split1(arg, sep=","):
    a, _, b = arg.partition(sep)
    return a.strip(), b.strip()


def dispatch_to_lua(name, arg=""):
    """One hyprlang dispatcher + its argument string → an hl.dsp expression."""
    name, arg = name.strip(), (arg or "").strip()
    if name.startswith("hl.") or name.startswith("("):
        return (name + " " + arg).strip()          # already Lua
    d = "hl.dsp."
    if name == "exec":
        return f"{d}exec_cmd({q(arg)})"
    if name == "execr":
        return f"{d}exec_raw({q(arg)})"
    if name == "exit":
        return f"{d}exit()"
    if name == "submap":
        return f"{d}submap({q(arg or 'reset')})"
    if name == "global":
        return f"{d}global({q(arg)})"
    if name == "workspace":
        return f"{d}focus({table(workspace=_num_or_str(arg))})"
    if name == "focusmonitor":
        return f"{d}focus({table(monitor=q(arg))})"
    if name == "movefocus":
        return f"{d}focus({table(direction=q(DIRS.get(arg, arg)))})"
    if name == "focuswindow":
        return f"{d}focus({table(window=_sel(arg))})"
    if name in ("movetoworkspace", "movetoworkspacesilent"):
        ws, sel = _split1(arg)
        follow = "false" if name.endswith("silent") else None
        return f"{d}window.move({table(workspace=_num_or_str(ws), follow=follow, window=_sel(sel))})"
    if name == "resizewindow":                      # bindm: resize by mouse drag
        return f"{d}window.resize()"
    if name == "movewindow":
        if not arg:                                 # bindm: move by mouse drag
            return f"{d}window.drag()"
        if arg.startswith("mon:"):
            return f"{d}window.move({table(monitor=q(arg[4:]))})"
        return f"{d}window.move({table(direction=q(DIRS.get(arg, arg)))})"
    if name in ("moveactive", "resizeactive", "movewindowpixel", "resizewindowpixel"):
        xy, sel = _split1(arg)
        if xy.startswith("exact "):
            xs, ys = xy[6:].split()
            rel = None
        else:
            xs, ys = xy.split()
            rel = "true"
        fn = "move" if name.startswith("move") else "resize"
        return f"{d}window.{fn}({table(x=xs, y=ys, relative=rel, window=_sel(sel))})"
    if name in ("killactive",):
        return f"{d}window.close()"
    if name == "closewindow":
        return f"{d}window.close({table(window=_sel(arg))})"
    if name == "killwindow":
        return f"{d}window.kill({table(window=_sel(arg))})"
    if name in ("togglefloating", "setfloating", "settiled"):
        action = {"togglefloating": "toggle", "setfloating": "enable", "settiled": "disable"}[name]
        return f"{d}window.float({table(action=q(action), window=_sel(arg))})"
    if name == "pin":
        return f"{d}window.pin({table(window=_sel(arg))})"
    if name == "centerwindow":
        return f"{d}window.center()"
    if name == "pseudo":
        return f"{d}window.pseudo({table(window=_sel(arg))})"
    if name == "fullscreen":
        mode, _, _ = arg.partition(" ")
        mode = {"": "fullscreen", "0": "fullscreen", "1": "maximized", "2": "fullscreen"}.get(mode)
        if mode is None:
            raise Untranslatable(f"fullscreen {arg!r}")
        return f"{d}window.fullscreen({table(mode=q(mode))})"
    if name == "fullscreenstate":
        i, c = (arg.split() + ["-1", "-1"])[:2]
        return f"{d}window.fullscreen_state({table(internal=i, client=c)})"
    if name == "tagwindow":
        tag, _, sel = arg.partition(" ")
        return f"{d}window.tag({table(tag=q(tag), window=_sel(sel))})"
    if name == "togglespecialworkspace":
        return f"{d}workspace.toggle_special({q(arg) if arg else ''})"
    if name == "togglesplit":
        return f'{d}layout("togglesplit")'
    if name == "movecursor":                        # movecursor X Y (layout px)
        xs, ys = arg.split()
        return f"{d}cursor.move({table(x=xs, y=ys)})"
    if name == "pass":
        return f"{d}pass({table(window=_sel(arg))})"
    if name == "dpms":
        act, _, mon = arg.partition(" ")
        action = {"on": "enable", "off": "disable", "toggle": "toggle", "": "toggle"}.get(act)
        if action is None:
            raise Untranslatable(f"dpms {arg!r}")
        return f"{d}dpms({table(action=q(action), monitor=_sel(mon))})"
    if name == "sendshortcut":
        parts = [p.strip() for p in arg.split(",", 2)]
        if len(parts) < 2:
            raise Untranslatable(f"sendshortcut {arg!r}")
        sel = parts[2] if len(parts) > 2 else None
        return f"{d}send_shortcut({table(mods=q(parts[0]), key=q(parts[1]), window=_sel(sel))})"
    raise Untranslatable(f"dispatcher {name!r}")


def dispatch_line_to_lua(line):
    """'workspace 1' / 'exec foo bar' → Lua dispatcher expression."""
    line = line.strip()
    if line.startswith("hl."):
        return line
    name, _, arg = line.partition(" ")
    return dispatch_to_lua(name, arg)


# ── the other way: a Lua dispatcher (as hyprdump.lua records it) → old form ──
def lua_to_dispatch(dsp, args):
    """('window.move', [{'workspace': 3}]) → ('movetoworkspace', '3').
    For Settings › Keybindings, which shows / edits binds in the old
    vocabulary on both versions. ('lua', '') for a function bind."""
    a = args[0] if args else None
    t = a if isinstance(a, dict) else {}
    win = t.get("window")
    tail = (" " + win) if win else ""
    if dsp == "lua-function":
        return "lua", ""
    if dsp == "exec_cmd":
        return "exec", str(a or "")
    if dsp == "exec_raw":
        return "execr", str(a or "")
    if dsp in ("exit", "global", "submap"):
        return dsp, "" if a is None else str(a)
    if dsp == "layout":
        return (str(a), "") if a in ("togglesplit",) else ("layoutmsg", str(a or ""))
    if dsp == "focus":
        if "workspace" in t:
            return "workspace", str(t["workspace"])
        if "direction" in t:
            return "movefocus", DIRS.get(t["direction"], t["direction"])
        if "monitor" in t:
            return "focusmonitor", str(t["monitor"])
        if win:
            return "focuswindow", win
    if dsp == "window.close":
        return ("closewindow", win) if win else ("killactive", "")
    if dsp == "window.kill":
        return "killwindow", win or ""
    if dsp == "window.float":
        name = {"toggle": "togglefloating", "enable": "setfloating", "on": "setfloating",
                "disable": "settiled", "off": "settiled"}.get(t.get("action", "toggle"), "togglefloating")
        return name, win or ""
    if dsp == "window.fullscreen":
        return "fullscreen", "1" if t.get("mode") in ("maximized", "1", 1) else "0"
    if dsp == "window.move":
        if "workspace" in t:
            silent = t.get("follow") is False
            return ("movetoworkspacesilent" if silent else "movetoworkspace"), \
                str(t["workspace"]) + ("," + win if win else "")
        if "direction" in t:
            return "movewindow", DIRS.get(t["direction"], t["direction"])
        if "x" in t and "y" in t:
            return "moveactive", f"{t['x']} {t['y']}"
    if dsp == "window.resize":
        if "x" in t and "y" in t:
            return "resizeactive", f"{t['x']} {t['y']}"
        return "resizewindow", ""
    if dsp == "window.drag":
        return "movewindow", ""
    if dsp in ("window.pin", "window.pseudo", "window.center"):
        return {"window.pin": "pin", "window.pseudo": "pseudo", "window.center": "centerwindow"}[dsp], win or ""
    if dsp == "window.tag":
        return "tagwindow", str(t.get("tag", "")) + tail
    if dsp == "workspace.toggle_special":
        return "togglespecialworkspace", "" if a is None else str(a)
    if dsp == "dpms":
        return "dpms", {"enable": "on", "disable": "off"}.get(t.get("action"), "toggle")
    # anything else: keep the Lua name, arguments as JSON (shown, not edited)
    return dsp, json.dumps(args) if args else ""


# hyprlang bind kinds ↔ hl.bind options
KIND_OPTS = {
    "bind": {}, "binde": {"repeating": True}, "bindl": {"locked": True},
    "bindel": {"locked": True, "repeating": True}, "bindn": {"non_consuming": True},
    "bindr": {"release": True}, "bindm": {"mouse": True}, "bindln": {"locked": True, "non_consuming": True},
}


def opts_to_kind(opts):
    flags = {k for k, v in (opts or {}).items() if v is True}
    for kind, want in sorted(KIND_OPTS.items(), key=lambda kv: -len(kv[1])):
        if want and set(want) <= flags:
            return kind
    return "bind"


def kind_to_lua_opts(kind, description=None):
    parts = [f"{k} = true" for k in KIND_OPTS.get(kind, {})]
    if description:
        parts.append(f"description = {q(description)}")
    return "{ " + ", ".join(parts) + " }" if parts else "{}"


# ── keyword ─────────────────────────────────────────────────────────────────
_GRADIENT = re.compile(r"^((?:rgba?\([0-9a-fA-F,\s.]+\)|0x[0-9a-fA-F]+)\s*)+(\d+deg)?$")


def value_to_lua(v):
    v = v.strip()
    if v in ("[[EMPTY]]", ""):
        return '""'
    low = v.lower()
    if low in ("true", "yes", "on"):
        return "true"
    if low in ("false", "no", "off"):
        return "false"
    if re.fullmatch(r"-?\d+(\.\d+)?", v):
        return v
    if _GRADIENT.match(v):
        colors = re.findall(r"rgba?\([^)]*\)|0x[0-9a-fA-F]+", v)
        angle = re.search(r"(\d+)deg", v)
        if len(colors) > 1 or angle:
            cs = ", ".join(q(c) for c in colors)
            return "{ colors = { " + cs + " }" + (f", angle = {angle.group(1)}" if angle else "") + " }"
        return q(colors[0])
    return q(v)


def monitor_rule_to_lua(rule):
    """'NAME,mode,pos,scale[,mirror,X][,transform,N]' / 'NAME,disable' → hl.monitor{…}."""
    f = [x.strip() for x in rule.split(",")]
    out = {"output": q(f[0])}
    if len(f) >= 2 and f[1] in ("disable", "disabled"):
        out["disabled"] = "true"
        return "hl.monitor(" + table(**out) + ")"
    if len(f) < 4:
        raise Untranslatable(f"monitor {rule!r}")
    out["mode"], out["position"] = q(f[1]), q(f[2])
    out["scale"] = f[3] if re.fullmatch(r"\d+(\.\d+)?", f[3]) else q(f[3])
    rest = f[4:]
    for k, v in zip(rest[0::2], rest[1::2]):
        if k in ("mirror",):
            out["mirror"] = q(v)
        elif k in ("transform", "bitdepth", "vrr"):
            out[k] = v
        else:
            raise Untranslatable(f"monitor option {k!r}")
    return "hl.monitor(" + table(**out) + ")"


def keyword_to_lua(opt, val):
    opt = opt.strip()
    if opt == "monitor":
        return monitor_rule_to_lua(val)
    if opt in ("bind", "unbind", "windowrule", "layerrule", "env", "exec", "source"):
        raise Untranslatable(f"keyword {opt}")
    key = opt.replace(":", ".")
    return f"hl.config({{ [{q(key)}] = {value_to_lua(val)} }})"


# ── whole requests ──────────────────────────────────────────────────────────
def translate_request(req):
    """A .socket.sock request in the old dialect → the 0.57 one.
    'dispatch X' → 'dispatch hl.dsp…', 'keyword a:b v' → 'eval hl.config…',
    '[[BATCH]]a ; b' item by item; 'j/…' queries and the rest unchanged."""
    if not is_lua():
        return req
    if req.startswith("[[BATCH]]"):
        items = [x.strip() for x in req[len("[[BATCH]]"):].split(";")]
        return "[[BATCH]]" + " ; ".join(_translate_one(x) for x in items if x)
    return _translate_one(req)


def _translate_one(cmd):
    flags = ""
    m = re.match(r"^((?:[jra]/)*)(.*)$", cmd, re.S)     # j/ r/ prefixes
    if m:
        flags, cmd = m.group(1), m.group(2)
    verb, _, rest = cmd.partition(" ")
    if verb == "dispatch":
        return flags + "dispatch " + dispatch_line_to_lua(rest)
    if verb == "keyword":
        opt, _, val = rest.strip().partition(" ")
        return flags + "eval " + keyword_to_lua(opt, val)
    return flags + cmd


# ── hyprctl front end ───────────────────────────────────────────────────────
def hyprctl(argv):
    """Act like hyprctl ARGV, translating dispatch / keyword / --batch."""
    if not is_lua():
        os.execv(REAL_HYPRCTL, [REAL_HYPRCTL] + argv)
    flags, i = [], 0
    while i < len(argv) and argv[i].startswith("-") and argv[i] != "--batch":
        flags.append(argv[i])
        if argv[i] in ("-i", "--instance"):         # takes a value
            i += 1
            flags.append(argv[i])
        i += 1
    rest = argv[i:]
    try:
        if rest and rest[0] == "--batch":
            items = [x.strip() for x in " ".join(rest[1:]).split(";")]
            out = " ; ".join(_translate_one(x) for x in items if x)
            new = flags + ["--batch", out]
        elif rest and rest[0] == "dispatch":
            new = flags + ["dispatch", dispatch_line_to_lua(" ".join(rest[1:]))]
        elif rest and rest[0] == "keyword":
            if len(rest) < 3:
                raise Untranslatable("keyword needs an option and a value")
            new = flags + ["eval", keyword_to_lua(rest[1], " ".join(rest[2:]))]
        else:
            new = argv
    except Untranslatable as e:
        print(f"hyprctl (hyperize shim): can't translate for Lua config: {e}", file=sys.stderr)
        return 2
    os.execv(REAL_HYPRCTL, [REAL_HYPRCTL] + new)


def main():
    if len(sys.argv) >= 2 and sys.argv[1] == "hyprctl":
        return hyprctl(sys.argv[2:])
    if len(sys.argv) == 2 and sys.argv[1] == "mode":
        # for shell scripts:  if hyprlua.py mode >/dev/null; then …Lua… fi
        lua = is_lua()
        print("lua" if lua else "conf")
        return 0 if lua else 1
    if len(sys.argv) >= 3 and sys.argv[1] == "print":
        os.environ.setdefault("HYPERIZE_HYPR_LUA", "1")
        line = " ".join(sys.argv[2:])
        try:
            print(translate_request(line))
        except Untranslatable as e:
            print(f"untranslatable: {e}", file=sys.stderr)
            return 2
        return 0
    print(__doc__.strip(), file=sys.stderr)
    return 1


if __name__ == "__main__":
    sys.exit(main())
