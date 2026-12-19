-- Minimal HUD overlay listing active macOS + Hammerspoon window shortcuts.
-- Toggle with Ctrl+Option+/ (dismiss with Esc, Ctrl+Option+/, or click).
local M = {}

local KEY_SLASH = 44 -- kVK_ANSI_Slash
local KEY_ESC = 53 -- kVK_Escape
local WIDTH = 700
local HEIGHT = 455

local webview = nil
local visible = false
local escHotkey = nil
local clickTap = nil
local toggleHotkey = nil
local hsLayerActive = true
local needsAccessibility = false

local function escapeHtml(str)
  return (str:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

local function renderRows(rows)
  local out = {}
  for _, row in ipairs(rows) do
    local keys = {}
    for _, k in ipairs(row.keys) do
      table.insert(keys, "<kbd>" .. escapeHtml(k) .. "</kbd>")
    end
    local note = row.note and ("<span class='note'>" .. escapeHtml(row.note) .. "</span>") or ""
    table.insert(
      out,
      string.format(
        "<div class='row'><span class='keys'>%s</span><span class='desc'>%s%s</span></div>",
        table.concat(keys, ""),
        escapeHtml(row.desc),
        note
      )
    )
  end
  return table.concat(out, "\n")
end

local function buildHtml(hsEnabled)
  local windowRows = {
    { keys = { "⌃", "⌥", "H" }, desc = "Left", note = hsEnabled and "1/2 → 1/3 → 2/3" or "50%" },
    { keys = { "⌃", "⌥", "L" }, desc = "Right", note = hsEnabled and "1/2 → 2/3 → 1/3" or "50%" },
    { keys = { "⌃", "⌥", "." }, desc = "Fill screen", note = hsEnabled and "toggle" or nil },
    { keys = { "⌃", "⌥", "C" }, desc = "Center window" },
    { keys = { "⌃", "⌥", "R" }, desc = "Return to previous size" },
    { keys = { "⌃", "⌥", "I" }, desc = "Top right", note = hsEnabled and "1/2 → 2/3 → 1/3" or "quarter" },
    { keys = { "⌃", "⌥", "M" }, desc = "Bottom right", note = hsEnabled and "1/2 → 2/3 → 1/3" or "quarter" },
  }
  if hsEnabled then
    table.insert(windowRows, { keys = { "⌃", "⌥", "K" }, desc = "Move to upper display" })
    table.insert(windowRows, { keys = { "⌃", "⌥", "J" }, desc = "Move to lower display" })
  end

  local arrangeRows = {
    { keys = { "⌃", "⇧", "H" }, desc = "Left & Right" },
    { keys = { "⌃", "⇧", "L" }, desc = "Right & Left" },
    { keys = { "⌃", "⌥", "⇧", "H" }, desc = "Left & Quarters" },
    { keys = { "⌃", "⌥", "⇧", "L" }, desc = "Right & Quarters" },
    { keys = { "⌃", "⌥", "⌫" }, desc = "Remove from Set", note = "Stage Manager" },
  }

  local spaceRows = {
    { keys = { "⌥", "1–5" }, desc = "Switch to Desktop 1–5" },
    { keys = { "⌃", "⌥", "[" }, desc = "Previous Space" },
    { keys = { "⌃", "⌥", "]" }, desc = "Next Space" },
    { keys = { "⌃", "⌥", "⇥" }, desc = "Next window on Space" },
    { keys = { "⌘", "`" }, desc = "Next window of app" },
    { keys = { "⌃", "↑ / ↓" }, desc = "Mission Control / App Exposé" },
  }

  local modeBadge
  if hsEnabled then
    modeBadge = "Native + Hammerspoon"
  elseif needsAccessibility then
    modeBadge = "Native only (enable HS Accessibility)"
  else
    modeBadge = "Native macOS only"
  end

  return string.format(
    [[<!doctype html>
<html>
<head>
<meta charset="utf-8">
<style>
  :root {
    --bg: rgba(248, 248, 250, 0.94);
    --border: rgba(0, 0, 0, 0.10);
    --text: #1d1d1f;
    --muted: #6e6e73;
    --section: #86868b;
    --kbd-bg: rgba(0, 0, 0, 0.06);
    --kbd-border: rgba(0, 0, 0, 0.12);
    --badge-bg: rgba(0, 122, 255, 0.12);
    --badge-fg: #0066cc;
    --divider: rgba(0, 0, 0, 0.07);
  }
  @media (prefers-color-scheme: dark) {
    :root {
      --bg: rgba(28, 28, 30, 0.94);
      --border: rgba(255, 255, 255, 0.14);
      --text: #f5f5f7;
      --muted: #98989d;
      --section: #8e8e93;
      --kbd-bg: rgba(255, 255, 255, 0.10);
      --kbd-border: rgba(255, 255, 255, 0.16);
      --badge-bg: rgba(10, 132, 255, 0.22);
      --badge-fg: #64b5ff;
      --divider: rgba(255, 255, 255, 0.08);
    }
  }
  * { box-sizing: border-box; margin: 0; padding: 0; }
  html, body {
    width: 100%%;
    height: 100%%;
    background: transparent;
    font-family: -apple-system, BlinkMacSystemFont, "SF Pro Text", sans-serif;
    color: var(--text);
    -webkit-font-smoothing: antialiased;
    user-select: none;
    overflow: hidden;
  }
  .card {
    width: 100%%;
    height: 100%%;
    background: var(--bg);
    border: 1px solid var(--border);
    border-radius: 16px;
    padding: 18px 22px 14px;
    display: flex;
    flex-direction: column;
    justify-content: space-between;
  }
  .header {
    display: flex;
    align-items: center;
    justify-content: space-between;
    padding-bottom: 10px;
    border-bottom: 1px solid var(--divider);
  }
  .title {
    font-size: 14px;
    font-weight: 600;
    letter-spacing: -0.01em;
  }
  .badge {
    font-size: 11px;
    font-weight: 500;
    padding: 3px 9px;
    border-radius: 999px;
    background: var(--badge-bg);
    color: var(--badge-fg);
  }
  .grid {
    display: grid;
    grid-template-columns: 1.05fr 1fr;
    gap: 24px;
    padding: 12px 0;
    flex: 1;
  }
  .col {
    display: flex;
    flex-direction: column;
    gap: 14px;
  }
  h2 {
    font-size: 10px;
    font-weight: 600;
    text-transform: uppercase;
    letter-spacing: 0.06em;
    color: var(--section);
    margin-bottom: 6px;
  }
  .row {
    display: flex;
    align-items: center;
    justify-content: space-between;
    gap: 10px;
    padding: 3.5px 0;
    font-size: 12.5px;
    line-height: 1.3;
  }
  .keys {
    display: inline-flex;
    align-items: center;
    gap: 3px;
    flex-shrink: 0;
  }
  kbd {
    display: inline-flex;
    align-items: center;
    justify-content: center;
    min-width: 21px;
    height: 21px;
    padding: 0 5px;
    border-radius: 5px;
    background: var(--kbd-bg);
    border: 1px solid var(--kbd-border);
    font-family: "SF Mono", "Lilex", ui-monospace, monospace;
    font-size: 11px;
    font-weight: 500;
  }
  .desc {
    text-align: right;
    color: var(--text);
  }
  .note {
    display: inline-block;
    margin-left: 6px;
    font-size: 11px;
    color: var(--muted);
  }
  .footer {
    display: flex;
    justify-content: space-between;
    align-items: center;
    padding-top: 9px;
    border-top: 1px solid var(--divider);
    font-size: 11px;
    color: var(--muted);
  }
</style>
</head>
<body>
  <div class="card">
    <div class="header">
      <div class="title">Window Shortcuts</div>
      <div class="badge">%s</div>
    </div>
    <div class="grid">
      <div class="col">
        <div>
          <h2>Windows</h2>
          %s
        </div>
      </div>
      <div class="col">
        <div>
          <h2>Arrange &amp; Stage Manager</h2>
          %s
        </div>
        <div>
          <h2>Spaces &amp; Focus</h2>
          %s
        </div>
      </div>
    </div>
    <div class="footer">
      <span>HRM: D+F / J+K = ⌃⌥ &middot; A+F = ⌃⇧ &middot; A+D+F = ⌃⌥⇧</span>
      <span>Esc, click, or ⌃⌥/ to close</span>
    </div>
  </div>
</body>
</html>]],
    escapeHtml(modeBadge),
    renderRows(windowRows),
    renderRows(arrangeRows),
    renderRows(spaceRows)
  )
end

local function activeScreenFrame()
  local win = hs.window.focusedWindow()
  local screen = (win and win:screen()) or hs.screen.mainScreen()
  return screen:frame()
end

local function centeredRect()
  local sf = activeScreenFrame()
  return {
    x = sf.x + math.floor((sf.w - WIDTH) / 2),
    y = sf.y + math.floor((sf.h - HEIGHT) / 2),
    w = WIDTH,
    h = HEIGHT,
  }
end

function M.hide()
  if not visible then
    return
  end
  visible = false
  if webview then
    webview:hide()
  end
  if escHotkey then
    escHotkey:disable()
  end
  if clickTap then
    clickTap:stop()
  end
end

function M.show()
  local rect = centeredRect()
  if not webview then
    webview = hs.webview.new(rect)
    webview:windowStyle({ "borderless" })
    webview:transparent(true)
    webview:shadow(true)
    webview:level(hs.drawing.windowLevels.modalPanel)
    webview:behaviorAsLabels({ "canJoinAllSpaces", "transient" })
    webview:allowTextEntry(false)
  else
    webview:frame(rect)
  end

  webview:html(buildHtml(hsLayerActive))
  webview:show()
  visible = true

  if not escHotkey then
    escHotkey = hs.hotkey.new({}, KEY_ESC, M.hide)
  end
  escHotkey:enable()

  if hs.accessibilityState() then
    if not clickTap then
      clickTap = hs.eventtap.new({ hs.eventtap.event.types.leftMouseDown }, function()
        M.hide()
        return false
      end)
    end
    clickTap:start()
  end
end

function M.toggle()
  if visible then
    M.hide()
  else
    M.show()
  end
end

function M.setup(opts)
  hsLayerActive = opts and opts.hsEnabled or false
  needsAccessibility = opts and opts.needsAccessibility or false
  if not toggleHotkey then
    toggleHotkey = hs.hotkey.bind({ "ctrl", "alt" }, KEY_SLASH, M.toggle)
  end
  return M
end

return M
