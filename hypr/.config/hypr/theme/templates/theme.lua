-- Hyprland's themed values — the only colours / font hyprland.lua takes from
-- the desktop theme. RENDERED by set-accent.sh from theme/templates/theme.lua
-- (the accent token is filled in, and the Mocha hexes are swapped for the active theme's
-- by rice-theme.py), and font_family is set by set-font.py. Edit the
-- template, not ~/.config/hypr/theme.lua: the next accent pick overwrites it.
return {
    -- the focused window: the accent, fading along the border
    active_border   = { colors = { "rgba(@@ACCENT@@ff)", "rgba(@@ACCENT@@aa)" }, angle = 135 },
    -- the rest: the popups' surface1 outline
    inactive_border = "rgba(45475ae6)",
    -- the soft drop shadow under every window card
    shadow          = "rgba(11111b99)",
    shadow_inactive = "rgba(11111b55)",
    -- Hyprland's own text (group bars …)
    font_family     = "JetBrainsMono Nerd Font",
}
