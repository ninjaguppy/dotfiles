-- Hammerspoon on honeycrisp. Stowed from ~/dotfiles/hammerspoon.
-- Only job so far: Cmd + mouse on windows, as SUPER + mouse in Hyprland
-- (hypr/.config/hypr/config/binds.lua on crunchy-pear), working with AeroSpace:
--
--   Cmd + left drag   tiled window: drop it on another window; it goes on the
--                     edge of that window nearest the cursor (preview shown),
--                     splitting it across if needed (aerospace/drop-window.js).
--                     Floating window: moves it.
--   Cmd + right drag  resizes (tiled: through `aerospace resize`; floating:
--                     from the nearest corner).
--   Cmd + click       goes through to the app unchanged (replayed on release).

require("hs.ipc") -- lets the `hs` CLI talk to this instance
hs.autoLaunch(true)

hs.window.animationDuration = 0

local AS = "/opt/homebrew/bin/aerospace"
local DROP = os.getenv("HOME") .. "/.config/aerospace/drop-window.js"
local THRESHOLD = 4      -- points the mouse must travel before a click becomes a drag
local REPLAYED = 0x4C4B  -- eventSourceUserData marking clicks this file re-posts
local TOL = 6

local types = hs.eventtap.event.types
local props = hs.eventtap.event.properties

-- id -> { layout = "h_tiles"|"floating"|..., ws = "4" }
local function aerospaceWindows()
  local out = {}
  local text = hs.execute(AS .. " list-windows --all --format '%{window-id}|%{window-layout}|%{workspace}'")
  for id, layout, ws in (text or ""):gmatch("(%d+)|([^|\n]*)|([^\n]*)") do
    out[tonumber(id)] = { layout = layout, ws = ws }
  end
  return out
end

local function windowAt(p)
  for _, w in ipairs(hs.window.orderedWindows()) do
    if w:isStandard() and hs.geometry.point(p):inside(w:frame()) then return w end
  end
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

local s = nil -- the drag in progress, from mouse down to mouse up

local function begin(e)
  local info = aerospaceWindows()
  local id = s.win:id()
  local me = info[id]
  s.started = true
  s.floating = not me or me.layout == "floating"
  s.frame = s.win:frame()
  if s.button == "left" and not s.floating then
    s.mode = "drop"
    s.targets = {}
    for wid, w in pairs(info) do
      local hw = hs.window.get(wid)
      if wid ~= id and w.ws == me.ws and w.layout ~= "floating" and hw then
        s.targets[#s.targets + 1] = { id = wid, frame = hw:frame() }
      end
    end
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
  local p = hs.mouse.absolutePosition()
  s.dx, s.dy = p.x - s.start.x, p.y - s.start.y
  if not s.started then
    if math.abs(s.dx) < THRESHOLD and math.abs(s.dy) < THRESHOLD then return end
    begin(e)
  end
  if s.mode == "move" then
    s.win:setTopLeft({ x = s.frame.x + s.dx, y = s.frame.y + s.dy })
  elseif s.mode == "drop" then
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

local function finish()
  overlay:hide()
  if s.mode == "drop" and s.target then
    local id, target, side = s.win:id(), s.target.id, s.side
    hs.task.new("/usr/bin/osascript", function(_, out)
      out = (out or ""):gsub("%s+$", "")
      if out ~= "ok" then hs.alert.show("drop: " .. out) end
    end, { "-l", "JavaScript", DROP, tostring(id), tostring(target), side }):start()
  elseif s.mode == "resize" and not s.floating then
    sendResize(s) -- the rest of the way (also re-run when a call in flight returns)
  end
end

-- Event tap ------------------------------------------------------------------

local downTypes = { [types.leftMouseDown] = "left", [types.rightMouseDown] = "right" }
local dragTypes = { [types.leftMouseDragged] = true, [types.rightMouseDragged] = true }
local upTypes = { [types.leftMouseUp] = "left", [types.rightMouseUp] = "right" }

mouseTap = hs.eventtap.new({
  types.leftMouseDown, types.leftMouseDragged, types.leftMouseUp,
  types.rightMouseDown, types.rightMouseDragged, types.rightMouseUp,
}, function(e)
  if e:getProperty(props.eventSourceUserData) == REPLAYED then return false end
  local t = e:getType()

  if downTypes[t] then
    if s or not cmdOnly(e) then return false end
    local p = hs.mouse.absolutePosition()
    local win = windowAt(p)
    if not win then return false end
    s = { button = downTypes[t], win = win, start = p, down = e:copy(), started = false, dx = 0, dy = 0 }
    return true
  end

  if not s then return false end

  if dragTypes[t] then
    drag(e)
    return true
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
end)
mouseTap:start()

-- macOS turns off a tap that is slow to answer; turn it back on.
tapWatchdog = hs.timer.doEvery(5, function()
  if not mouseTap:isEnabled() then mouseTap:start() end
end)
