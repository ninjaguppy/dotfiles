-- Event hooks, adapted from AeroSpace's callbacks.
-- sketchybar's workspace/focus triggers are gone: noctalia follows Hyprland itself.

-- Logical size of a monitor (rotation and scale applied).
local function monitor_box(m)
    local w, h = m.width / m.scale, m.height / m.scale
    if m.transform % 2 == 1 then w, h = h, w end
    return m.x, m.y, w, h
end

local function warp(x, y)
    hl.dispatch(hl.dsp.cursor.move({ x = math.floor(x), y = math.floor(y) }))
end

-- AeroSpace `move-mouse window-force-center` (foo mode, c)
function CURSOR_TO_ACTIVE_WINDOW()
    local w = hl.get_active_window()
    if not w then return end
    warp(w.at.x + w.size.x / 2, w.at.y + w.size.y / 2)
end

-- AeroSpace's `on-focused-monitor-changed = move-mouse monitor-lazy-center` is
-- not ported as a hook: a monitor.focused handler that warps the cursor
-- fights the mouse when it crosses monitors (focus ping-pongs between them).
-- Hyprland already moves the cursor along when the keyboard changes monitor
-- (cursor:no_warps = false), so nothing is lost.
