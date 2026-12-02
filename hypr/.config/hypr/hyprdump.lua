-- hyprdump.lua — list the binds a hyprland.lua makes, without Hyprland.
--
--   lua hyprdump.lua ~/.config/hypr/hyprland.lua   → JSON on stdout
--
-- Runs the config against a recording stand-in for the `hl` API: hl.bind /
-- hl.unbind / hl.define_submap are recorded, every hl.dsp.* call returns a
-- {dsp = "window.move", args = {…}} descriptor, everything else is a no-op
-- (nothing is executed, configured or dispatched). Loops, helper functions
-- and variables in the config are therefore expanded exactly as Hyprland
-- would. Used by settings-keybinds.py (Settings › Keybindings) on
-- Hyprland ≥ 0.57, where `hyprctl binds -j` can't say what a Lua bind runs.
--
-- Per bind: key (the exact string given to hl.bind), opts, submap, dsp,
-- line (the call's line in the config file itself — for comments / groups)
-- and user = true when it came from keybinds-user.lua (Settings' overrides).

local cfg = assert(arg[1], "usage: lua hyprdump.lua path/to/hyprland.lua")
local binds, unbinds = {}, {}
local submap = ""

local function descriptor(path)
    return setmetatable({}, {
        __index = function(_, k) return descriptor(path .. "." .. k) end,
        __call = function(_, ...) return { dsp = path, args = { ... } } end,
    })
end

-- where a call comes from: the outermost line in the config file, and
-- whether keybinds-user.lua is on the way
local function origin()
    local line, user, lvl = nil, false, 3
    while true do
        local i = debug.getinfo(lvl, "Sl")
        if not i then break end
        if i.source == "@" .. cfg then line = i.currentline end
        if i.source:match("keybinds%-user%.lua$") then user = true end
        lvl = lvl + 1
    end
    return line, user
end

local inert                                  -- absorbs any use of a result
inert = setmetatable({}, { __index = function() return inert end, __call = function() return inert end })

hl = setmetatable({
    dsp = setmetatable({}, { __index = function(_, k) return descriptor(k) end }),
    bind = function(key, dsp, opts)
        local line, user = origin()
        if type(dsp) == "function" then dsp = { dsp = "lua-function", args = {} } end
        binds[#binds + 1] = { key = key, dsp = dsp, opts = opts or {}, submap = submap,
                              line = line, user = user }
        return inert
    end,
    unbind = function(key)
        local _, user = origin()
        unbinds[#unbinds + 1] = { key = key, user = user }
    end,
    define_submap = function(name, a, b)
        local prev = submap
        submap = name
        local fn = b or a
        if type(fn) == "function" then fn() end
        submap = prev
    end,
}, { __index = function() return function() return inert end end })

-- JSON: `args` are arrays, everything else keyed tables are objects
local function enc(v, as_array)
    local t = type(v)
    if t == "table" then
        local n = #v
        if as_array or (n > 0 and next(v, n > 0 and n or nil) == nil) then
            local o = {}
            for i = 1, n do o[i] = enc(v[i]) end
            return "[" .. table.concat(o, ",") .. "]"
        end
        local o = {}
        for k, x in pairs(v) do o[#o + 1] = enc(tostring(k)) .. ":" .. enc(x, k == "args") end
        return "{" .. table.concat(o, ",") .. "}"
    elseif t == "string" then
        return '"' .. v:gsub('[%c"\\]', function(c)
            local m = { ['"'] = '\\"', ["\\"] = "\\\\", ["\n"] = "\\n", ["\t"] = "\\t", ["\r"] = "\\r" }
            return m[c] or string.format("\\u%04x", c:byte())
        end) .. '"'
    elseif t == "number" or t == "boolean" then
        return tostring(v)
    end
    return "null"
end

dofile(cfg)
-- the config's global `vars` table (terminal, browser, …), if it has one:
-- lets settings-keybinds.py show "$browser" like hyprland.conf does
local vars = {}
if type(_G.vars) == "table" then
    for k, v in pairs(_G.vars) do if type(v) == "string" then vars[k] = v end end
end
io.write(enc({ binds = binds, unbinds = unbinds, vars = vars }), "\n")
