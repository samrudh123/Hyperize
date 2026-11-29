.pragma library
// Old-style Hyprland dispatch strings → Hyprland ≥ 0.57 Lua (hl.dsp.*).
// The QML twin of ~/.config/hypr/hyprlua.py, for Theme.dispatch() / exec():
// Quickshell's Hyprland.dispatch() writes to the socket itself, so the
// hyprctl shim can't translate for it. Only the dispatchers the shell uses;
// anything else throws (Theme.dispatch logs it) rather than guessing.

function str(s) {
    return '"' + String(s).replace(/\\/g, "\\\\").replace(/"/g, '\\"').replace(/\n/g, "\\n") + '"';
}

function numOrStr(v) {
    v = String(v).trim();
    return /^-?\d+$/.test(v) ? v : str(v);
}

function tbl(fields) {
    const parts = [];
    for (const k in fields)
        if (fields[k] !== undefined && fields[k] !== null && fields[k] !== "")
            parts.push(k + " = " + fields[k]);
    return parts.length ? "{ " + parts.join(", ") + " }" : "";
}

function sel(s) {
    s = (s || "").trim();
    return s ? str(s) : undefined;
}

// "workspace 3" / "focuswindow address:0x…" / "exec foo bar" → Lua expression
function translate(cmd) {
    cmd = String(cmd).trim();
    if (cmd.startsWith("hl."))
        return cmd;
    const sp = cmd.indexOf(" ");
    const name = sp < 0 ? cmd : cmd.slice(0, sp);
    const arg = sp < 0 ? "" : cmd.slice(sp + 1).trim();
    const d = "hl.dsp.";
    switch (name) {
    case "exec":
        return d + "exec_cmd(" + str(arg) + ")";
    case "exit":
        return d + "exit()";
    case "submap":
        return d + "submap(" + str(arg || "reset") + ")";
    case "workspace":
        return d + "focus(" + tbl({ workspace: numOrStr(arg) }) + ")";
    case "focuswindow":
        return d + "focus(" + tbl({ window: sel(arg) }) + ")";
    case "movetoworkspace":
    case "movetoworkspacesilent": {
        const c = arg.indexOf(",");
        const ws = c < 0 ? arg : arg.slice(0, c);
        const w = c < 0 ? "" : arg.slice(c + 1);
        return d + "window.move(" + tbl({
            workspace: numOrStr(ws),
            follow: name === "movetoworkspacesilent" ? "false" : undefined,
            window: sel(w)
        }) + ")";
    }
    case "closewindow":
        return d + "window.close(" + tbl({ window: sel(arg) }) + ")";
    case "togglefloating":
    case "setfloating":
    case "settiled": {
        const action = { togglefloating: "toggle", setfloating: "enable", settiled: "disable" }[name];
        return d + "window.float(" + tbl({ action: str(action), window: sel(arg) }) + ")";
    }
    case "pin":
        return d + "window.pin(" + tbl({ window: sel(arg) }) + ")";
    case "fullscreen": {
        const mode = { "": "fullscreen", "0": "fullscreen", "1": "maximized", "2": "fullscreen" }[arg];
        if (mode === undefined)
            break;
        return d + "window.fullscreen(" + tbl({ mode: str(mode) }) + ")";
    }
    }
    throw new Error("HyprLua: no Lua translation for dispatch '" + cmd + "'");
}
