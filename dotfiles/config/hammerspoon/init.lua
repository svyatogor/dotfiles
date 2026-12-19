require("hs.ipc")

-- Cmd+Space cycles enabled keyboard layouts instantly, bypassing the
-- delay macOS adds to its own input source shortcuts.
hs.hotkey.bind({ "cmd" }, "space", function()
  local layouts = hs.keycodes.layouts()
  local current = hs.fnutils.indexOf(layouts, hs.keycodes.currentLayout()) or 0
  hs.keycodes.setLayout(layouts[current % #layouts + 1])
end)

mouseFollow = require("mouse_follow")
windowManagement = require("window_management")
