-- Modal layer, adapted from AeroSpace's foo / resize / spacial modes.
-- Each mode recolors the active border (the Mac did this with JankyBorders).
--
--   ALT + Space        enter foo
--   foo:     Space/Escape leave, ` reloads
--            m n e i focus, HYPER + m n e i move window
--            k / h workspace prev / next, HYPER + k / h send window there
--            - / = resize, / tiles, , accordion (group), y maximize,
--            f float, p pin, c put cursor on window
--            r -> resize mode, o -> spacial mode
--   resize:  m n e i by 32px, SHIFT + m n e i by 8px; Space leaves, Escape -> foo
--   spacial: m n e i pull the window into the group in that direction, x pulls
--            it out; then back to foo. Space leaves, Escape -> foo

local MODE_COLORS = {
    reset   = MODE_COLOR_MAIN,
    foo     = MODE_COLOR_FOO,
    resize  = MODE_COLOR_RESIZE,
    spacial = MODE_COLOR_SPACIAL,
}

local function enter(mode)
    return function()
        hl.dispatch(hl.dsp.submap(mode))
        hl.config({ general = { col = { active_border = MODE_COLORS[mode] } } })
    end
end

local function bind_exits(back)
    hl.bind("Space",  enter("reset"))
    hl.bind("Escape", enter(back))
end

hl.bind("ALT + Space", enter("foo"))

hl.define_submap("foo", function()
    bind_exits("reset")
    hl.bind("grave", function()
        enter("reset")()
        hl.dispatch(hl.dsp.reload_config())
    end)

    hl.bind("code:20", hl.dsp.window.resize({ x = -64, y = -64, relative = true }), { repeating = true })
    hl.bind("code:21", hl.dsp.window.resize({ x =  64, y =  64, relative = true }), { repeating = true })
    hl.bind("slash",   hl.dsp.layout("togglesplit"))
    hl.bind("comma",   hl.dsp.group.toggle())

    for _, d in ipairs(DIRS) do
        hl.bind(d.key,                 hl.dsp.focus({ direction = d.name }))
        hl.bind(HYPER .. " + " .. d.key, hl.dsp.window.move({ direction = d.short }))
    end

    hl.bind("K",              hl.dsp.focus({ workspace = "m-1" }))
    hl.bind("H",              hl.dsp.focus({ workspace = "m+1" }))
    hl.bind(HYPER .. " + K",  hl.dsp.window.move({ workspace = "m-1", follow = false }))
    hl.bind(HYPER .. " + H",  hl.dsp.window.move({ workspace = "m+1", follow = false }))

    hl.bind("Y", hl.dsp.window.fullscreen({ mode = 1 }))
    hl.bind("F", hl.dsp.window.float({ action = "toggle" }))
    hl.bind("P", hl.dsp.window.pin())
    hl.bind("C", function() CURSOR_TO_ACTIVE_WINDOW() end)

    hl.bind("R", enter("resize"))
    hl.bind("O", enter("spacial"))
end)

hl.define_submap("resize", function()
    bind_exits("foo")
    local steps = {
        M = { x = -1, y = 0 }, N = { x = 0, y = -1 },
        E = { x = 0, y = 1 },  I = { x = 1, y = 0 },
    }
    for key, s in pairs(steps) do
        hl.bind(key,              hl.dsp.window.resize({ x = s.x * 32, y = s.y * 32, relative = true }), { repeating = true })
        hl.bind("SHIFT + " .. key, hl.dsp.window.resize({ x = s.x * 8,  y = s.y * 8,  relative = true }), { repeating = true })
    end
end)

hl.define_submap("spacial", function()
    bind_exits("foo")
    for _, d in ipairs(DIRS) do
        hl.bind(d.key, function()
            hl.dispatch(hl.dsp.window.move({ into_group = d.short }))
            enter("foo")()
        end)
    end
    hl.bind("X", function()
        hl.dispatch(hl.dsp.window.move({ out_of_group = true }))
        enter("foo")()
    end)
end)
