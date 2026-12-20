-- Cmd -> Ctrl: SUPER works in apps the way Cmd does on the Mac.
--
-- Each SUPER shortcut is turned into the app's Linux shortcut and sent to the
-- focused window with send_shortcut (SUPER+C -> CTRL+C, SUPER+SHIFT+T -> CTRL+SHIFT+T, ...).
--
-- Terminals are left alone: they get the real SUPER key. Ghostty (with the
-- super+ keybinds in ghostty/config) and WezTerm understand SUPER+C/V/T/W/N/
-- 1-9/+/-. tridactyl.editor is Ghostty too (ghostty-edit).
-- That is why these binds are non_consuming: the app also sees the original
-- SUPER key, which GTK, Qt and Firefox ignore.
--
-- Keys SUPER keeps for itself (binds.lua): Q, H, M, Space, Tab, and the
-- Cmd+Shift+3/4/5 screenshots.

local TERMINAL_CLASS = { "wezterm", "kitty", "ghostty", "[Kk]onsole", "Alacritty", "foot", "^tridactyl%.editor$" }
local TAB_DIGITS_ON_ALT = { "^firefox$", "^zen$" } -- Firefox on Linux switches tabs with ALT+digit

local function class_matches(patterns)
    local w = hl.get_active_window()
    if not w then return false end
    for _, p in ipairs(patterns) do
        if w.class:match(p) then return true end
    end
    return false
end

local function send(mods, key)
    hl.dispatch(hl.dsp.send_shortcut({ mods = mods, key = key }))
end

-- `to` is { mods, key } or a function returning one.
local function cmd(keys, to)
    hl.bind("SUPER + " .. keys, function()
        if class_matches(TERMINAL_CLASS) then return end
        local t = type(to) == "function" and to() or to
        send(t[1], t[2])
    end, { non_consuming = true, repeating = true })
end

local SKIP = { Q = true, H = true, M = true }
for c in ("ABCDEFGHIJKLMNOPQRSTUVWXYZ"):gmatch(".") do
    if not SKIP[c] then
        cmd(c,              { "CTRL", c })
        cmd("SHIFT + " .. c, { "CTRL SHIFT", c })
    end
end

for d = 1, 9 do
    cmd(DIGIT_CODE(d), function()
        return { class_matches(TAB_DIGITS_ON_ALT) and "ALT" or "CTRL", tostring(d) }
    end)
end
cmd(DIGIT_CODE(0), { "CTRL", "0" })

cmd("comma",     { "CTRL", "comma" })   -- preferences
cmd("period",    { "CTRL", "period" })
cmd("slash",     { "CTRL", "slash" })
cmd(KEY_MINUS,   { "CTRL", "minus" })   -- zoom out
cmd(KEY_EQUAL,   { "CTRL", "equal" })   -- zoom in
cmd("Return",    { "CTRL", "Return" })

-- Cmd+[ / ] back and forward, Cmd+Shift+[ / ] previous and next tab
cmd("bracketleft",          { "ALT", "Left" })
cmd("bracketright",         { "ALT", "Right" })
cmd("SHIFT + bracketleft",  { "CTRL", "Prior" })
cmd("SHIFT + bracketright", { "CTRL", "Next" })

-- Text navigation: Cmd+arrows go to line / document ends, Shift selects
cmd("Left",          { "",           "Home" })
cmd("Right",         { "",           "End" })
cmd("Up",            { "CTRL",       "Home" })
cmd("Down",          { "CTRL",       "End" })
cmd("SHIFT + Left",  { "SHIFT",      "Home" })
cmd("SHIFT + Right", { "SHIFT",      "End" })
cmd("SHIFT + Up",    { "CTRL SHIFT", "Home" })
cmd("SHIFT + Down",  { "CTRL SHIFT", "End" })

-- Cmd+Backspace deletes to the start of the line
hl.bind("SUPER + BackSpace", function()
    if class_matches(TERMINAL_CLASS) then return end
    send("SHIFT", "Home")
    send("", "BackSpace")
end, { non_consuming = true, repeating = true })
