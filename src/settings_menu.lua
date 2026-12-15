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

function M.update_about(self)
  if I.pressed("b") or I.pressed("y") or I.pressed("start") then
    self.about = nil
    A.play("click", 0.4)
  end
end

local function draw_about()
  UI.banner("prairie", "About & Credits", "OPEN RANGE    /    v" .. require("src.version").number)
  G.setFont(Fonts.big)
  G.setColor(UI.gold)
  G.print("Open Range contributors", 26, 160)
  G.setFont(Fonts.menu)
  G.setColor(UI.ink)
  G.print("Built with LÖVE, OpenBallistics and LuaSocket", 26, 191)
  G.print("Handheld distribution via PortMaster", 26, 215)
  G.setColor(UI.mint)
  G.print("Code   MPL-2.0       Art and music   CC BY-SA 4.0", 26, 254)
  G.print("Documentation and screenshots   CC BY 4.0", 26, 278)
  G.setColor(UI.muted)
  G.print("github.com/Zenkormalorvi/OpenRange", 26, 308)
  G.setColor(UI.line)
  G.rectangle("fill", 20, 346, 600, 1)
  G.setColor(UI.gold)
  G.print("For entertainment only. The simulation may be inaccurate.", 26, 362)
  G.setColor(UI.ink)
  G.print("Do not use for real-world training or safety decisions.", 26, 388)
  UI.footer("{b} Back")
end

function M.turn(self)
  if I.pressed("y") then
    self.about = true
    A.play("click", 0.4)
    return true
  end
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
  if self.about then return draw_about() end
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
  UI.footer(item and "{a} Change" or "{a} Done", "{b} Back", "{x} / {select} Handheld    {y} About    {zoomout} / {zoomin} Page")
end

return M
