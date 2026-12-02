-- User keybind overrides — written by Settings › Keybindings
-- (~/.config/hypr/settings-keybinds.py). Loaded at the END of hyprland.lua,
-- so each hl.unbind drops the original combo and the hl.bind after it adds
-- the new one. Edit binds in Settings (or reset them there) rather than by
-- hand: this file is regenerated from the `-- override:` markers (its twin
-- keybinds-user.conf, for Hyprland 0.53, is written at the same time).

-- An empty submap: while Settings records a new combo it switches here so the
-- keys reach the panel instead of firing their binds. Escape leaves it.
hl.define_submap("kbcapture", function()
    hl.bind("Escape", hl.dsp.submap("reset"))
end)

-- override: SUPER|return -> SUPER | Z
-- (Terminal)
hl.unbind("SUPER + Return")
hl.bind("SUPER + Z", hl.dsp.exec_cmd("ghostty"), { description = "Terminal" })
