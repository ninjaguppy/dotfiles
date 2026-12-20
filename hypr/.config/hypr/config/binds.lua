-- Keybinds, matching the Mac (AeroSpace + macOS) key for key.
--
--   ALT          window manager layer, same keys as AeroSpace
--   HYPER        SUPER+CTRL+ALT+SHIFT from the ZMK keyboard: focus (m n e i),
--                workspace next/prev (h k), terminal (Return), notifications (A)
--   SUPER        acts like Cmd: system shortcuts (Cmd+Q, Cmd+Space, Cmd+Tab,
--                Cmd+Shift+4 ...) plus Cmd -> Ctrl translation for apps
--                (cmd_keys.lua)
--   ALT+Space    modal layer (modes.lua)
--
-- Directions follow Colemak-DH: m = left, n = down, e = up, i = right.

HYPER = "SUPER + CONTROL + ALT + SHIFT"
local WM = "ALT"
local CMD = "SUPER"

local noctCall = "noctalia msg "
local launchPrefix = "uwsm app -- " -- if you are not using UWSM, make this empty (e.g. "")

-- Bind digits by physical keycode so they work on any layout.
-- Digit d -> evdev keycode: 1..9 => 10..18, 0 => 19
function DIGIT_CODE(d)
    return "code:" .. (d == 0 and 19 or (9 + d))
end
KEY_MINUS = "code:20"
KEY_EQUAL = "code:21"

DIRS = {
    { key = "M", name = "left",  short = "l" },
    { key = "N", name = "down",  short = "d" },
    { key = "E", name = "up",    short = "u" },
    { key = "I", name = "right", short = "r" },
}

--------------------------------------
---- WINDOW MANAGER (AeroSpace) ----
--------------------------------------

-- Layouts: alt-/ tiles (flip split), alt-, accordion (tab group)
hl.bind(WM .. " + slash", hl.dsp.layout("togglesplit"))
hl.bind(WM .. " + comma", hl.dsp.group.toggle())
hl.bind(HYPER .. " + comma",  hl.dsp.group.prev())
hl.bind(HYPER .. " + period", hl.dsp.group.next())

-- Focus: HYPER + m/n/e/i. Crosses onto the other monitor at the screen edge.
for _, d in ipairs(DIRS) do
    hl.bind(HYPER .. " + " .. d.key, hl.dsp.focus({ direction = d.name }))
end

-- Resize: alt-shift-minus / alt-shift-equal
hl.bind(WM .. " + SHIFT + " .. KEY_MINUS, hl.dsp.window.resize({ x = -50, y = -50, relative = true }), { repeating = true })
hl.bind(WM .. " + SHIFT + " .. KEY_EQUAL, hl.dsp.window.resize({ x =  50, y =  50, relative = true }), { repeating = true })

-- alt-y: AeroSpace fullscreen (maximize, the bar stays)
hl.bind(WM .. " + Y", hl.dsp.window.fullscreen({ mode = 1 }))

-- Workspaces: alt-<key> focuses, alt-shift-<key> sends the window without following.
-- Which monitor each lives on: workspaces.lua.
for i = 1, 6 do
    hl.bind(WM .. " + " .. DIGIT_CODE(i),         hl.dsp.focus({ workspace = i }))
    hl.bind(WM .. " + SHIFT + " .. DIGIT_CODE(i), hl.dsp.window.move({ workspace = i, follow = false }))
end
for _, name in ipairs(LETTER_WORKSPACES) do
    if name ~= "M" then -- alt-m stays free, as on the Mac
        hl.bind(WM .. " + " .. name, hl.dsp.focus({ workspace = "name:" .. name }))
    end
    hl.bind(WM .. " + SHIFT + " .. name, hl.dsp.window.move({ workspace = "name:" .. name, follow = false }))
end

hl.bind(WM .. " + G",           hl.dsp.focus({ workspace = "name:gaming" }))
hl.bind(WM .. " + Tab",         hl.dsp.focus({ workspace = "previous" })) -- workspace-back-and-forth
hl.bind(WM .. " + SHIFT + Tab", hl.dsp.workspace.move({ monitor = "+1" })) -- move-workspace-to-monitor next
hl.bind(HYPER .. " + H",        hl.dsp.focus({ workspace = "m+1" }))
hl.bind(HYPER .. " + K",        hl.dsp.focus({ workspace = "m-1" }))

-- Scratchpad: cmd-alt-p shows it (the Mac's nsp workspace); Cmd+H / Cmd+M put windows there
hl.bind(CMD .. " + ALT + P", hl.dsp.workspace.toggle_special())

-- Monitors (new). Brackets point at the monitor: [ = left (portrait), ] = right.
--   alt-[ / ]        focus that monitor
--   alt-shift-[ / ]  send the window there and follow it
--   alt-ctrl-[ / ]   send the whole workspace there
for _, m in ipairs({ { key = "bracketleft", dir = "l" }, { key = "bracketright", dir = "r" } }) do
    hl.bind(WM .. " + " .. m.key,             hl.dsp.focus({ monitor = m.dir }))
    hl.bind(WM .. " + SHIFT + " .. m.key,     hl.dsp.window.move({ monitor = m.dir, follow = true }))
    hl.bind(WM .. " + CONTROL + " .. m.key,   hl.dsp.workspace.move({ monitor = m.dir }))
end

------------------------------
---- SYSTEM (macOS Cmd) ----
------------------------------

hl.bind(CMD .. " + Q",                hl.dsp.window.close())                                  -- Cmd+Q
hl.bind(CMD .. " + Space",            hl.dsp.exec_cmd(noctCall .. "panel-toggle launcher"))   -- Spotlight
hl.bind(CMD .. " + CONTROL + Space",  hl.dsp.exec_cmd(noctCall .. "panel-toggle launcher /emo")) -- emoji picker
hl.bind(CMD .. " + Tab",              hl.dsp.exec_cmd(noctCall .. "window-switcher"))         -- Cmd+Tab
hl.bind(CMD .. " + H",                hl.dsp.window.move({ workspace = "special", follow = false })) -- hide
hl.bind(CMD .. " + M",                hl.dsp.window.move({ workspace = "special", follow = false })) -- minimize
hl.bind(CMD .. " + CONTROL + Q",      hl.dsp.exec_cmd(noctCall .. "session lock"))            -- lock screen
hl.bind(CMD .. " + CONTROL + SHIFT + Q", hl.dsp.exec_cmd(noctCall .. "session lock; sleep 1; " .. noctCall .. "dpms-off")) -- lock + screens off (processes keep running)
hl.bind(CMD .. " + CONTROL + F",      hl.dsp.window.fullscreen())                             -- real fullscreen
hl.bind(CMD .. " + ALT + Escape",     hl.dsp.exec_cmd("hyprctl kill"))                        -- force quit (click a window)
hl.bind(CMD .. " + SHIFT + " .. DIGIT_CODE(3), hl.dsp.exec_cmd(noctCall .. "screenshot-fullscreen"))
hl.bind(CMD .. " + SHIFT + " .. DIGIT_CODE(4), hl.dsp.exec_cmd(noctCall .. "screenshot-region"))
hl.bind(CMD .. " + SHIFT + " .. DIGIT_CODE(5), hl.dsp.exec_cmd(noctCall .. "screenshot-region"))
hl.bind("Print",                      hl.dsp.exec_cmd(noctCall .. "screenshot-region"))
hl.bind("CONTROL + SHIFT + Escape",   hl.dsp.exec_cmd(launchPrefix .. TERMINAL .. " -e btop"))

-- Mouse: SUPER + left drag moves, SUPER + right drag resizes, SUPER + wheel changes workspace,
-- SUPER + SHIFT + wheel sends the window to the other monitor
hl.bind(CMD .. " + mouse:272",          hl.dsp.window.drag())
hl.bind(CMD .. " + mouse:273",          hl.dsp.window.resize())
hl.bind(CMD .. " + mouse_down",         hl.dsp.focus({ workspace = "m-1" }))
hl.bind(CMD .. " + mouse_up",           hl.dsp.focus({ workspace = "m+1" }))
hl.bind(CMD .. " + SHIFT + mouse_up",   hl.dsp.window.move({ monitor = "-1" }))
hl.bind(CMD .. " + SHIFT + mouse_down", hl.dsp.window.move({ monitor = "+1" }))

-------------------------------------
---- SYSTEM & APPS (Cmd+Ctrl) ----
-------------------------------------
-- SUPER+CTRL is the "system" layer, next to Cmd+Ctrl+Q (lock), Cmd+Ctrl+F
-- (fullscreen) and Cmd+Ctrl+Space (emoji) above. Apps never see SUPER+CTRL
-- (cmd_keys.lua only translates SUPER and SUPER+SHIFT), so nothing collides.
-- D is left free: Cmd+Ctrl+D is Look Up on the Mac.
local SYS = CMD .. " + CONTROL"

hl.bind(SYS .. " + B",      hl.dsp.exec_cmd(launchPrefix .. BROWSER))
hl.bind(SYS .. " + E",      hl.dsp.exec_cmd(launchPrefix .. FILE_MANAGER))          -- files (F is fullscreen)
hl.bind(SYS .. " + A",      hl.dsp.exec_cmd(launchPrefix .. TERMINAL .. " -e btop")) -- Activity Monitor
hl.bind(SYS .. " + V",      hl.dsp.exec_cmd(noctCall .. "panel-toggle clipboard"))
hl.bind(SYS .. " + X",      hl.dsp.exec_cmd(noctCall .. "panel-toggle control-center"))
hl.bind(SYS .. " + comma",  hl.dsp.exec_cmd(noctCall .. "settings-toggle"))         -- like Cmd+, for the desktop
hl.bind(SYS .. " + W",      hl.dsp.exec_cmd(noctCall .. "panel-toggle wallpaper"))
hl.bind(SYS .. " + P",      hl.dsp.exec_cmd(noctCall .. "panel-toggle session"))    -- power menu
hl.bind(SYS .. " + C",      hl.dsp.exec_cmd("hyprpicker -a -n"))                   -- color picker
-- Kept on HYPER (N is focus-down there, so notifications sit on A)
hl.bind(HYPER .. " + Return", hl.dsp.exec_cmd(launchPrefix .. TERMINAL))
hl.bind(HYPER .. " + A",      hl.dsp.exec_cmd(noctCall .. "panel-toggle control-center notifications"))
hl.bind("XF86Calculator",   hl.dsp.exec_cmd(launchPrefix .. CALCULATOR))

-- Screen zoom: Cmd+Option+minus / equal, as macOS accessibility zoom
local function zoomfunction(value)
    local zoomvalue = hl.get_config("cursor:zoom_factor")
    hl.config({ cursor = { zoom_factor = math.max(1.0, math.min(3.0, zoomvalue + value)) } })
end
hl.bind(CMD .. " + ALT + " .. KEY_MINUS, function() zoomfunction(-0.3) end, { repeating = true })
hl.bind(CMD .. " + ALT + " .. KEY_EQUAL, function() zoomfunction(0.3) end,  { repeating = true })

---------------------------
---- HARDWARE CONTROLS ----
---------------------------

hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd(noctCall .. "volume-up"),   { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd(noctCall .. "volume-down"), { locked = true, repeating = true })
hl.bind("XF86AudioMute",        hl.dsp.exec_cmd(noctCall .. "volume-mute"), { locked = true })
hl.bind("XF86AudioMicMute",     hl.dsp.exec_cmd(noctCall .. "mic-mute"),    { locked = true })
hl.bind("XF86AudioPlay",        hl.dsp.exec_cmd(noctCall .. "media toggle"),   { locked = true })
hl.bind("XF86AudioPause",       hl.dsp.exec_cmd(noctCall .. "media toggle"),   { locked = true })
hl.bind("XF86AudioNext",        hl.dsp.exec_cmd(noctCall .. "media next"),     { locked = true })
hl.bind("XF86AudioPrev",        hl.dsp.exec_cmd(noctCall .. "media previous"), { locked = true })
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd(noctCall .. "brightness-up"),   { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd(noctCall .. "brightness-down"), { locked = true, repeating = true })
