-- The NuPhy firmware taps F18/F19/F20 just before it leaves for Bluetooth
-- channel 1/2/3 (see ~/.config/qmk/nuphy-air75v2/keymap.c). Send the MX Master
-- to the same machine. Nothing is exchanged between the machines: each one
-- only talks to the mouse while the mouse is connected to it.
local M = {}

-- keyboard channel signal -> 0-based mouse channel of the same machine
M.mouseHost = { f18 = 0, f19 = 1, f20 = 2 }

local hidapitester = "/opt/homebrew/bin/hidapitester"
-- MX Master 3S: HID++ CHANGE_HOST (0x1814) lives at feature index 0x0A,
-- function 1 is setCurrentHost.
local changeHost = "0x11,0xFF,0x0A,0x1A,"

local function sendMouseTo(host)
  hs.task.new(hidapitester, nil, {
    "--vidpid", "046D:B034", "--usagePage", "0xFF43", "--usage", "0x0202",
    "--open", "--length", "20", "--send-output", changeHost .. host,
  }):start()
end

for key, host in pairs(M.mouseHost) do
  hs.hotkey.bind({}, key, function() sendMouseTo(host) end)
end

return M
