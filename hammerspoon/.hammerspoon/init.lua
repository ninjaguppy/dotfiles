-- Hammerspoon on honeycrisp. Stowed from ~/dotfiles/hammerspoon.
-- Hyper+/ opens the hotkeys & command palette (palette.lua). Main job:
-- Cmd + mouse on windows, as SUPER + mouse in Hyprland
-- (hypr/.config/hypr/config/binds.lua on crunchy-pear), working with AeroSpace:
--
--   Cmd + left drag   tiled window: picks it up (floating, under the cursor);
--                     let go over another window and it goes on that window's
--                     edge nearest the cursor (preview shown), splitting it
--                     across if needed (aerospace/drop-window.js).
--                     Floating window: moves it.
--   Cmd + right drag  resizes (tiled: through `aerospace resize`; floating:
--                     from the nearest corner).
--   Cmd + click       goes through to the app unchanged (replayed on release).

require("hs.ipc") -- lets the `hs` CLI talk to this instance
hs.autoLaunch(true)

-- Load extensions now: Hammerspoon loads them on first use and print()s a line
-- when it does, and a print inside the mouse handler can fail (it goes to any
-- `hs` CLI that has connected) and abort the drag.
for _, m in ipairs({ "hs.alert", "hs.canvas", "hs.eventtap", "hs.geometry", "hs.inspect",
  "hs.mouse", "hs.screen", "hs.task", "hs.timer", "hs.window", "hs.window.filter",
  "hs.hotkey", "hs.webview", "hs.webview.usercontent", "hs.drawing" }) do
  require(m)
end

-- Hyper+/ : hotkeys & command palette (palette.lua, palette.html)
palette = require("palette")

hs.window.animationDuration = 0

local AS = "/opt/homebrew/bin/aerospace"
local DROP = os.getenv("HOME") .. "/.config/aerospace/drop-window.js"
local THRESHOLD = 4      -- points the mouse must travel before a click becomes a drag
local REPLAYED = 0x4C4B  -- eventSourceUserData marking clicks this file re-posts
local TOL = 6
local GAP = 10           -- inner gaps in aerospace.toml
local GLIDE = 0.18       -- seconds a dropped window glides into its slot

-- dragDebug = "/path/to/file" (via `hs -c`) appends each mouse event, the drag
-- state and the drop steps to that file. A file, not print(): console output is echoed to
-- `hs -c` callers, which floods the console.
dragDebug = false
local function debugLog(line)
  local f = io.open(dragDebug, "a")
  if f then f:write(os.date("%H:%M:%S "), line, "\n") f:close() end
end

local types = hs.eventtap.event.types
local props = hs.eventtap.event.properties

-- id -> { layout = "h_tiles"|"floating"|..., ws = "4", visible = true }
local function aerospaceWindows()
  local out = {}
  local text = hs.execute(AS .. " list-windows --all --format '%{window-id}|%{window-layout}|%{workspace}|%{workspace-is-visible}'")
  for id, layout, ws, vis in (text or ""):gmatch("(%d+)|([^|\n]*)|([^|\n]*)|([^\n]*)") do
    out[tonumber(id)] = { layout = layout, ws = ws, visible = vis == "true" }
  end
  return out
end

-- Topmost window under p that AeroSpace manages. Others (Firefox's
-- Picture-in-Picture, which floats over everything) are not grabbed.
local function windowAt(p)
  local managed = aerospaceWindows()
  for _, w in ipairs(hs.window.orderedWindows()) do
    if managed[w:id()] and hs.geometry.point(p):inside(w:frame()) then return w end
  end
end

local s = nil -- the drag in progress, from mouse down to mouse up

-- Layout memory --------------------------------------------------------------
-- After a drop, the split goes back to where it was before the dropped window
-- arrived. Each visible workspace's tiled window frames are recorded once the
-- layout settles, keyed by which windows are there; after a drop, the sizes
-- last seen for the remaining windows are re-applied along the root's axis.
-- windowLayouts[ws][key] = { [id] = frame }; global so `hs -c` can inspect it.
windowLayouts = {}
local quietUntil = 0 -- no recording while a drop is rearranging windows

local function setKey(ids)
  table.sort(ids)
  return table.concat(ids, ",")
end

local function record()
  if s or hs.timer.secondsSinceEpoch() < quietUntil then return end
  local byWs = {}
  for id, w in pairs(aerospaceWindows()) do
    local hw = w.visible and w.layout ~= "floating" and hs.window.get(id)
    if hw then
      byWs[w.ws] = byWs[w.ws] or {}
      byWs[w.ws][id] = hw:frame().table
    end
  end
  for ws, frames in pairs(byWs) do
    local ids = {}
    for id in pairs(frames) do ids[#ids + 1] = id end
    windowLayouts[ws] = windowLayouts[ws] or {}
    windowLayouts[ws][setKey(ids)] = frames
  end
end

local recordSoon
recordSoon = hs.timer.delayed.new(0.7, function()
  if s or hs.timer.secondsSinceEpoch() < quietUntil then
    recordSoon:start() -- try again once things are quiet
  else
    record()
  end
end)
local wf = hs.window.filter
wf.setLogLevel("error") -- its chatter floods the console (and any `hs -c` caller)
layoutWatcher = wf.new(true):subscribe(
  { wf.windowCreated, wf.windowDestroyed, wf.windowMoved, wf.windowVisible, wf.windowNotVisible },
  function() recordSoon:start() end)
recordSoon:start()

-- Re-apply the last sizes recorded for ws's tiled windows other than `dropped`.
local function restoreSplit(ws, dropped, done)
  local info = aerospaceWindows()
  local ids = {}
  for id, w in pairs(info) do
    if w.ws == ws and w.layout ~= "floating" and id ~= dropped then ids[#ids + 1] = id end
  end
  local old = windowLayouts[ws] and windowLayouts[ws][setKey(ids)]
  if not old then
    if dragDebug then debugLog("restoreSplit: no recorded layout for " .. setKey(ids)) end
    return done()
  end
  local root = hs.execute(AS .. " list-windows --workspace " .. ws ..
    " --format '%{workspace-root-container-layout}'"):match("%S+") or ""
  local x = root:sub(1, 1) == "h"
  local lo, hi = math.huge, -math.huge
  for _, f in pairs(old) do
    local a, b = x and f.x or f.y, x and f.x + f.w or f.y + f.h
    lo, hi = math.min(lo, a), math.max(hi, b)
  end
  -- `aerospace resize` sizes include half the inner gap on each inner side.
  local cmds = {}
  for pass = 1, 2 do
    for id, f in pairs(old) do
      local a, len = x and f.x or f.y, x and f.w or f.h
      local n = len
      if a > lo + TOL then n = n + GAP / 2 end
      if a + len < hi - TOL then n = n + GAP / 2 end
      cmds[#cmds + 1] = string.format("%s resize --window-id %d %s %d 2>/dev/null",
        AS, id, x and "width" or "height", math.floor(n + 0.5))
    end
  end
  if dragDebug then debugLog("restoreSplit: " .. table.concat(cmds, "; "):gsub(AS .. " ", ""):gsub(" 2>/dev/null", "")) end
  hs.task.new("/bin/sh", function() done() end, { "-c", table.concat(cmds, "; ") }):start()
end

local function cmdOnly(e)
  local f = e:getFlags()
  return f.cmd and not (f.alt or f.ctrl or f.shift)
end

-- Preview of where a tiled window will land ------------------------------

local overlay = hs.canvas.new({ x = 0, y = 0, w = 1, h = 1 })
overlay:level(hs.canvas.windowLevels.overlay)
overlay[1] = {
  type = "rectangle", action = "strokeAndFill",
  fillColor = { red = 0.5, green = 0.19, blue = 0.8, alpha = 0.25 },
  strokeColor = { red = 0.5, green = 0.19, blue = 0.8, alpha = 0.9 },
  strokeWidth = 3, roundedRectRadii = { xRadius = 8, yRadius = 8 },
}

local function half(f, side)
  if side == "left" then return { x = f.x, y = f.y, w = f.w / 2, h = f.h } end
  if side == "right" then return { x = f.x + f.w / 2, y = f.y, w = f.w / 2, h = f.h } end
  if side == "up" then return { x = f.x, y = f.y, w = f.w, h = f.h / 2 } end
  return { x = f.x, y = f.y + f.h / 2, w = f.w, h = f.h / 2 }
end

-- Where a window dropped on `side` of f will (about) end up: that half of f,
-- less the inner gap between the two.
local function slot(f, side)
  local hw, hh = (f.w - GAP) / 2, (f.h - GAP) / 2
  if side == "left" then return { x = f.x, y = f.y, w = hw, h = f.h } end
  if side == "right" then return { x = f.x + f.w - hw, y = f.y, w = hw, h = f.h } end
  if side == "up" then return { x = f.x, y = f.y, w = f.w, h = hh } end
  return { x = f.x, y = f.y + f.h - hh, w = f.w, h = hh }
end

-- Nearest edge of f to p.
local function sideOf(f, p)
  local px, py = (p.x - f.x) / f.w, (p.y - f.y) / f.h
  local best, side = px, "left"
  if 1 - px < best then best, side = 1 - px, "right" end
  if py < best then best, side = py, "up" end
  if 1 - py < best then side = "down" end
  return side
end

-- Drag state ---------------------------------------------------------------


local function begin(e)
  local info = aerospaceWindows()
  local id = s.win:id()
  local me = info[id]
  s.started = true
  s.floating = not me or me.layout == "floating"
  s.frame = s.win:frame()
  if s.button == "left" and not s.floating then
    -- Pick the window up: float it under the cursor, holding it where it was
    -- grabbed; the other tiles close the gap. It goes back in on release.
    s.mode = "drop"
    s.ws = me.ws
    local f, p = s.frame, s.start
    s.grabX, s.grabY = (p.x - f.x) / f.w, (p.y - f.y) / f.h
    hs.execute(AS .. " layout --window-id " .. id .. " floating")
    s.win:focus()
    s.frame = s.win:frame()
    s.targets = {}
    for wid, w in pairs(info) do
      if wid ~= id and w.ws == me.ws and w.layout ~= "floating" and hs.window.get(wid) then
        s.targets[#s.targets + 1] = { id = wid, win = hs.window.get(wid) }
      end
    end
    s.refreshed = 0
  elseif s.button == "left" then
    s.mode = "move"
  else
    s.mode = "resize"
    local p = s.start
    s.fromLeft = p.x < s.frame.x + s.frame.w / 2
    s.fromTop = p.y < s.frame.y + s.frame.h / 2
    if not s.floating then
      -- Grow toward the cursor's side, unless that side is the edge of the
      -- tiling (nothing to push there): then the other edge moves instead.
      local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
      for wid, w in pairs(info) do
        local hw = hs.window.get(wid)
        if w.ws == me.ws and w.layout ~= "floating" and hw then
          local f = hw:frame()
          minX, minY = math.min(minX, f.x), math.min(minY, f.y)
          maxX, maxY = math.max(maxX, f.x + f.w), math.max(maxY, f.y + f.h)
        end
      end
      local f = s.frame
      local atL, atR = f.x <= minX + TOL, f.x + f.w >= maxX - TOL
      local atT, atB = f.y <= minY + TOL, f.y + f.h >= maxY - TOL
      local rightEdge = not s.fromLeft
      if atR and not atL then rightEdge = false elseif atL and not atR then rightEdge = true end
      local bottomEdge = not s.fromTop
      if atB and not atT then bottomEdge = false elseif atT and not atB then bottomEdge = true end
      s.signX, s.signY = rightEdge and 1 or -1, bottomEdge and 1 or -1
      s.sentW, s.sentH, s.busy = 0, 0, false
    end
  end
end

-- One `aerospace resize` at a time; each sends what the mouse moved since the
-- last, so the window keeps up without queueing a call per mouse event.
local function sendResize(st)
  if st.busy then return end
  local w = math.floor(st.dx * st.signX + 0.5) - st.sentW
  local h = math.floor(st.dy * st.signY + 0.5) - st.sentH
  local args
  if math.abs(w) >= 2 then
    args = { "resize", "--window-id", tostring(st.win:id()), "width", (w > 0 and "+" or "") .. w }
    st.sentW = st.sentW + w
  elseif math.abs(h) >= 2 then
    args = { "resize", "--window-id", tostring(st.win:id()), "height", (h > 0 and "+" or "") .. h }
    st.sentH = st.sentH + h
  else
    return
  end
  st.busy = true
  hs.task.new(AS, function()
    st.busy = false
    sendResize(st)
  end, args):start()
end

local function drag(e)
  local p = e:location()
  s.dx, s.dy = p.x - s.start.x, p.y - s.start.y
  if not s.started then
    if math.abs(s.dx) < THRESHOLD and math.abs(s.dy) < THRESHOLD then return end
    begin(e)
  end
  if s.mode == "move" then
    s.win:setTopLeft({ x = s.frame.x + s.dx, y = s.frame.y + s.dy })
  elseif s.mode == "drop" then
    s.win:setTopLeft({ x = p.x - s.grabX * s.frame.w, y = p.y - s.grabY * s.frame.h })
    -- The tiles re-lay out once the window floats; re-read where they are.
    local now = hs.timer.secondsSinceEpoch()
    if now - s.refreshed > 0.1 then
      s.refreshed = now
      for _, t in ipairs(s.targets) do t.frame = t.win:frame() end
    end
    s.target, s.side = nil, nil
    for _, t in ipairs(s.targets) do
      if hs.geometry.point(p):inside(t.frame) then s.target, s.side = t, sideOf(t.frame, p) break end
    end
    if s.target then
      overlay:frame(half(s.target.frame, s.side)):show()
    else
      overlay:hide()
    end
  elseif s.floating then
    local f = s.frame
    local x, y, w, h = f.x, f.y, f.w, f.h
    if s.fromLeft then x, w = f.x + s.dx, f.w - s.dx else w = f.w + s.dx end
    if s.fromTop then y, h = f.y + s.dy, f.h - s.dy else h = f.h + s.dy end
    if w > 80 and h > 60 then s.win:setFrame({ x = x, y = y, w = w, h = h }) end
  else
    sendResize(s)
  end
end

-- Drop window `id` on `side` of window `target` (drop-window.js), then put the
-- split back (restoreSplit). Global, so it can be run as `hs -c 'dropWindow(...)'`.
function dropWindow(id, target, side, ws)
  quietUntil = math.huge
  hs.task.new("/usr/bin/osascript", function(_, out)
    out = (out or ""):gsub("%s+$", "")
    if out ~= "ok" then
      hs.alert.show("drop: " .. out)
      quietUntil = 0
      return
    end
    restoreSplit(ws, id, function()
      quietUntil = hs.timer.secondsSinceEpoch() + 0.3
      recordSoon:start()
    end)
  end, { "-l", "JavaScript", DROP, tostring(id), tostring(target), side, dragDebug or nil }):start()
end

local function finish()
  overlay:hide()
  if s.mode == "drop" and s.target then
    -- Still floating, so AeroSpace leaves it alone: glide it into its slot
    -- first (AeroSpace itself never animates), then drop it into the tree.
    local win, target, side, ws = s.win, s.target, s.side, s.ws
    if dragDebug then
      debugLog(string.format("release: %d over %d side %s; glide %s -> %s", win:id(), target.id, side,
        hs.inspect(win:frame().table, { newline = "", indent = "" }),
        hs.inspect(slot(target.win:frame(), side), { newline = "", indent = "" })))
    end
    win:setFrame(slot(target.win:frame(), side), GLIDE)
    hs.timer.doAfter(GLIDE + 0.02, function() dropWindow(win:id(), target.id, side, ws) end)
  elseif s.mode == "drop" then
    -- Let go over no window: back into the tiling wherever AeroSpace puts it.
    hs.task.new(AS, nil, { "layout", "--window-id", tostring(s.win:id()), "tiling" }):start()
  elseif s.mode == "resize" and not s.floating then
    sendResize(s) -- the rest of the way (also re-run when a call in flight returns)
  end
end

-- Event tap ------------------------------------------------------------------

local downTypes = { [types.leftMouseDown] = "left", [types.rightMouseDown] = "right" }
local dragTypes = { [types.leftMouseDragged] = true, [types.rightMouseDragged] = true }
local upTypes = { [types.leftMouseUp] = "left", [types.rightMouseUp] = "right" }

local function onMouse(e)
  if e:getProperty(props.eventSourceUserData) == REPLAYED then return false end
  local t = e:getType()

  if downTypes[t] then
    if s or not cmdOnly(e) then return false end
    local p = e:location()
    local win = windowAt(p)
    if not win then return false end
    s = { button = downTypes[t], win = win, start = p, down = e:copy(), started = false, dx = 0, dy = 0 }
    return true
  end

  if not s then return false end

  if dragTypes[t] then
    drag(e)
    -- Pass it on as a plain move: a swallowed drag event leaves the pointer
    -- where it was, and the app under it never saw the mouse go down.
    e:setType(types.mouseMoved)
    return false
  end

  if upTypes[t] and upTypes[t] == s.button then
    if s.started then
      finish()
    else
      -- A Cmd-click after all: give the app its click.
      s.down:setProperty(props.eventSourceUserData, REPLAYED):post()
      e:copy():setProperty(props.eventSourceUserData, REPLAYED):post()
    end
    s = nil
    return true
  end
  return false
end

local names = {}
for k, v in pairs(types) do names[v] = k end
mouseTap = hs.eventtap.new({
  types.leftMouseDown, types.leftMouseDragged, types.leftMouseUp,
  types.rightMouseDown, types.rightMouseDragged, types.rightMouseUp,
}, function(e)
  local ok, res = pcall(onMouse, e)
  if not ok then
    if dragDebug then debugLog("ERROR " .. tostring(res)) end
    print("mouseTap error: " .. tostring(res))
    s = nil
    overlay:hide()
    return false
  end
  if dragDebug then
    local f = e:getFlags()
    debugLog(string.format("%s cmd=%s alt=%s ctrl=%s shift=%s fn=%s -> %s | s=%s mode=%s started=%s target=%s",
      names[e:getType()] or e:getType(), tostring(f.cmd), tostring(f.alt), tostring(f.ctrl), tostring(f.shift),
      tostring(f.fn), tostring(res), s and s.button or "-", s and tostring(s.mode) or "-",
      s and tostring(s.started) or "-", s and s.target and tostring(s.target.id) or "-"))
  end
  return res
end)
mouseTap:start()

-- macOS turns off a tap that is slow to answer; turn it back on.
tapWatchdog = hs.timer.doEvery(5, function()
  if not mouseTap:isEnabled() then mouseTap:start() end
end)
