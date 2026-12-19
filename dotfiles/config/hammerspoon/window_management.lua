-- Optional Hammerspoon enhancement layer on top of native macOS window shortcuts.
--
-- Native macOS handles Spaces (Option+1..5, Ctrl+Option+[/]), window cycling
-- (Ctrl+Option+Tab), multi-window Arrange (Ctrl+Option+Shift+H/L/K), and
-- Stage Manager's Remove Window from Set (Ctrl+Option+Backspace).
--
-- This module upgrades single-window tiling with width cycling (1/2 -> 1/3 -> 2/3
-- on left, 1/2 -> 2/3 -> 1/3 on right) and adds display-agnostic monitor moves
-- on Ctrl+Option+K/J. Disable per machine with `mise run window-shortcuts:disable`
-- or `mise run window-shortcuts:disable-hammerspoon`.
local M = { enabled = false, hotkeys = {} }

local GAP = 8
local TOLERANCE = 24
local MODS = { "ctrl", "alt" }

-- Hardware ANSI keycodes (HIToolbox Events.h) so bindings work regardless of
-- whether English or Russian layout is active at load time or keypress time.
local KEY = {
  H = 4,
  C = 8,
  R = 15,
  I = 34,
  L = 37,
  J = 38,
  K = 40,
  M = 46,
  PERIOD = 47,
}

local previousFrames = {}

local function stateDir()
  local xdg = os.getenv("XDG_CONFIG_HOME")
  if xdg and xdg ~= "" then
    return xdg .. "/macos-window-shortcuts"
  end
  return (os.getenv("HOME") or "") .. "/.config/macos-window-shortcuts"
end

local function isGloballyDisabled()
  if os.getenv("MACOS_WINDOW_SHORTCUTS") == "0" then
    return true
  end
  return hs.fs.attributes(stateDir() .. "/disabled") ~= nil
end

local function isHammerspoonLayerDisabled()
  return hs.fs.attributes(stateDir() .. "/hammerspoon-disabled") ~= nil
end

local function usableFrame(screen)
  local sf = screen:frame()
  return {
    x = sf.x + GAP,
    y = sf.y + GAP,
    w = sf.w - (GAP * 2),
    h = sf.h - (GAP * 2),
  }
end

local function closeEnough(a, b)
  return math.abs(a - b) <= TOLERANCE
end

local function frameMatches(cur, target)
  return closeEnough(cur.x, target.x)
    and closeEnough(cur.y, target.y)
    and closeEnough(cur.w, target.w)
    and closeEnough(cur.h, target.h)
end

local function rectFor(screen, side, fraction, vertical)
  local u = usableFrame(screen)
  local w = math.floor((u.w - GAP) * fraction)
  local x = side == "left" and u.x or (u.x + u.w - w)
  local y = u.y
  local h = u.h

  if vertical == "top" then
    h = math.floor((u.h - GAP) / 2)
  elseif vertical == "bottom" then
    h = math.floor((u.h - GAP) / 2)
    y = u.y + u.h - h
  end

  return { x = x, y = y, w = w, h = h }
end

local function rememberFrame(win)
  local id = win:id()
  if id and not previousFrames[id] then
    previousFrames[id] = win:frame()
  end
end

local function applyCycle(side, fractions, vertical)
  local win = hs.window.focusedWindow()
  if not win or not win:isStandard() then
    return
  end

  local screen = win:screen()
  local cur = win:frame()
  local targets = {}
  local matched = nil

  for idx, frac in ipairs(fractions) do
    local t = rectFor(screen, side, frac, vertical)
    targets[idx] = t
    if not matched and frameMatches(cur, t) then
      matched = idx
    end
  end

  if not matched then
    rememberFrame(win)
  end

  local nextIdx = matched and ((matched % #targets) + 1) or 1
  win:setFrame(targets[nextIdx], 0)
end

local function fillWindow()
  local win = hs.window.focusedWindow()
  if not win or not win:isStandard() then
    return
  end
  local target = usableFrame(win:screen())
  local id = win:id()
  if frameMatches(win:frame(), target) and id and previousFrames[id] then
    win:setFrame(previousFrames[id], 0)
    previousFrames[id] = nil
    return
  end
  rememberFrame(win)
  win:setFrame(target, 0)
end

local function centerWindow()
  local win = hs.window.focusedWindow()
  if not win or not win:isStandard() then
    return
  end
  rememberFrame(win)
  local u = usableFrame(win:screen())
  local f = win:frame()
  local w = math.min(f.w, u.w)
  local h = math.min(f.h, u.h)
  win:setFrame({
    x = u.x + math.floor((u.w - w) / 2),
    y = u.y + math.floor((u.h - h) / 2),
    w = w,
    h = h,
  }, 0)
end

local function restoreWindow()
  local win = hs.window.focusedWindow()
  if not win then
    return
  end
  local id = win:id()
  local prev = id and previousFrames[id]
  if prev then
    win:setFrame(prev, 0)
    previousFrames[id] = nil
  end
end

local function moveToDisplay(direction)
  local win = hs.window.focusedWindow()
  if not win or not win:isStandard() then
    return
  end
  if #hs.screen.allScreens() < 2 then
    return
  end

  local current = win:screen()
  local target
  if direction == "up" then
    target = current:toNorth() or current:previous()
  else
    target = current:toSouth() or current:next()
  end

  if not target or target == current then
    return
  end

  win:moveToScreen(target, false, true, 0)
  local f = win:frame()
  hs.mouse.absolutePosition({ x = f.x + f.w / 2, y = f.y + f.h / 2 })
end

local function bind(keycode, fn)
  table.insert(M.hotkeys, hs.hotkey.bind(MODS, keycode, fn))
end

if not isGloballyDisabled() then
  local hsRequested = not isHammerspoonLayerDisabled()
  local hasAccessibility = hs.accessibilityState()
  local hsLayerEnabled = hsRequested and hasAccessibility

  M.cheatsheet = require("window_cheatsheet").setup({
    hsEnabled = hsLayerEnabled,
    needsAccessibility = hsRequested and not hasAccessibility,
  })

  if hsLayerEnabled then
    M.enabled = true

    -- Left cycles 1/2 -> 1/3 -> 2/3; right cycles 1/2 -> 2/3 -> 1/3 so two taps
    -- on each side produce the 1/3 left + 2/3 right layout.
    bind(KEY.H, function() applyCycle("left", { 1 / 2, 1 / 3, 2 / 3 }, nil) end)
    bind(KEY.L, function() applyCycle("right", { 1 / 2, 2 / 3, 1 / 3 }, nil) end)
    bind(KEY.I, function() applyCycle("right", { 1 / 2, 2 / 3, 1 / 3 }, "top") end)
    bind(KEY.M, function() applyCycle("right", { 1 / 2, 2 / 3, 1 / 3 }, "bottom") end)

    bind(KEY.PERIOD, fillWindow)
    bind(KEY.C, centerWindow)
    bind(KEY.R, restoreWindow)

    bind(KEY.K, function() moveToDisplay("up") end)
    bind(KEY.J, function() moveToDisplay("down") end)
  end
end

return M
