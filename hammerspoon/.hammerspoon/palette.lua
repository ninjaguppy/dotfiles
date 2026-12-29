-- Hotkeys & command palette: Hyper+/ toggles a centred panel (palette.html)
-- with every system hotkey in cards and a search bar that runs commands.
-- The data comes from ~/dotfiles/alfred/palette/palette.py (`panel`), which
-- reads aerospace.toml, skhdrc, karabiner.json and Keyboard Maestro on each
-- open; items run through `palette.py run <arg>` in the window that was
-- focused before the panel opened. (The same script feeds Alfred's `keys`.)

local M = {}

local PY = os.getenv("HOME") .. "/dotfiles/alfred/palette/palette.py"
local HTML = hs.configdir .. "/palette.html"
local W, H = 1440, 900   -- at most; never closer than 50 pt to the screen edges

local wv, prevWin, cache, loaded

local function frame()
  local s = hs.screen.mainScreen():frame()
  local w, h = math.min(W, s.w - 100), math.min(H, s.h - 100)
  return { x = s.x + (s.w - w) / 2, y = s.y + (s.h - h) / 2, w = w, h = h }
end

local function push()
  if wv and loaded and cache then wv:evaluateJavaScript("setData(" .. cache .. ")") end
end

-- Re-read the configs in the background; the panel shows the last copy until then.
local function refresh()
  hs.task.new(PY, function(code, out)
    if code == 0 and out and out:sub(1, 1) == "{" then
      cache = out
      push()
    end
  end, { "panel" }):start()
end

function M.hide()
  if wv and wv:isVisible() then wv:hide() end
end

local function run(arg)
  M.hide()
  -- Give focus back first: AeroSpace commands act on the focused window.
  if prevWin and prevWin:isStandard() then prevWin:focus() end
  hs.timer.doAfter(0.08, function()
    hs.task.new(PY, nil, { "run", arg }):start()
  end)
end

local function build()
  local uc = hs.webview.usercontent.new("palette")
  uc:setCallback(function(msg)
    local b = msg.body or {}
    if b.run then run(b.run) elseif b.close then
      M.hide()
      if prevWin then prevWin:focus() end
    end
  end)
  wv = hs.webview.new(frame(), { developerExtrasEnabled = false }, uc)
  wv:windowStyle({ "borderless" })
    :transparent(true)
    :allowTextEntry(true)
    :shadow(true)
    :level(hs.drawing.windowLevels.modalPanel)
    :behaviorAsLabels({ "moveToActiveSpace", "transient" })
    :navigationCallback(function(action)
      if action == "didFinishNavigation" then
        loaded = true
        push()
        wv:evaluateJavaScript("reset()")
      end
    end)
    :windowCallback(function(action, _, state)
      -- Clicking anywhere else closes the panel.
      if action == "focusChange" and state == false then M.hide() end
    end)
  wv:url("file://" .. HTML)
end

function M.show()
  prevWin = hs.window.focusedWindow()
  if not wv then build() end
  wv:frame(frame())
  wv:show()
  wv:bringToFront(true)
  hs.focus()
  local w = wv:hswindow()
  if w then w:focus() end
  if loaded then wv:evaluateJavaScript("reset()") end
  refresh()
end

-- For testing from a shell: hs -q -c 'palette.eval("...")'
function M.eval(js)
  if wv then wv:evaluateJavaScript(js) end
end

function M.toggle()
  if wv and wv:isVisible() then M.hide() else M.show() end
end

M.hotkey = hs.hotkey.bind({ "cmd", "alt", "ctrl", "shift" }, "/", M.toggle)
refresh()   -- warm the cache so the first open is instant

return M
