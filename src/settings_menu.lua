-- Six rows per page, with the same continuous Up/Down loop as before.
local A = require("src.audio")
local Fonts = require("src.fonts")
local I = require("src.input")
local UI = require("src.guide")
local Handheld = require("src.handheld_menu")
local G = love.graphics
local M = {}
local groups = { "Feedback", "Play rules", "System" }
local rows = 6

local function page(sel) return math.ceil(sel / rows) end

M.update_handheld = Handheld.update

function M.turn(self)
  if I.pressed("x") or I.pressed("select") then
    self.handheld = { sel = 1 }
    A.play("click", 0.4)
    return true
  end
  local dir = I.pressed("zoomout") and -1 or (I.pressed("zoomin") and 1)
  if not dir then return false end
  self.sel = ((page(self.sel) - 1 + dir) % #groups) * rows + 1
  A.play("click", 0.3)
  return true
end

function M.draw(self)
  if self.handheld then return Handheld.draw(self) end
  local tab = page(self.sel)
  UI.banner("desert", "Settings", "OPEN RANGE    /    SYSTEM")
  UI.tabs(groups, tab, true)
  G.setFont(Fonts.menu)
  for k = 1, rows do
    local i = (tab - 1) * rows + k
    local y = 191 + (k - 1) * 29
    local item = self.SETTINGS[i]
    local on = self.sel == i
    if on then
      G.setColor(UI.gold)
      G.rectangle("fill", 20, y, 600, 28, 4)
    end
    G.setColor(on and UI.dark or UI.ink)
    G.print(item and item.name or "Done", 32, y + 4)
    if item then
      local label = "?"
      for n, v in ipairs(item.values) do
        if self.app.settings[item.key] == v then label = item.labels[n]; break end
      end
      G.setColor(on and UI.dark or UI.muted)
      G.printf(on and ("<  " .. label .. "  >") or label, 305, y + 4, 299, "right")
    end
  end
  G.setColor(UI.line)
  G.rectangle("fill", 20, 372, 600, 1)
  local item = self.SETTINGS[self.sel]
  G.setColor(UI.muted)
  G.setFont(Fonts.medium)
  G.printf(item and (item.help or "Use left and right to change this setting.") or "Save settings and return.", 30, 379, 580, "left")
  UI.footer(item and "{a} Change" or "{a} Done", "{b} Back", "{x} / {select} Handheld     {zoomout} / {zoomin} Page")
end

return M
