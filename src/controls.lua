-- Show both devices together, even if a connected stick moves while reading.
local I = require("src.input")
local UI = require("src.guide")
local F = require("src.fonts")
local G = love.graphics
local Controls = {}

-- Shared prompts use the live bindings, including swapped or remapped buttons.
-- An optional third column overrides a keyboard-specific description on pad.
local gameplay = {
  {"Aim", "W A S D", "Left stick"},
  {"Fine aim", "I J K L", "Right stick"},
  {"Elevation", "Up / Down", "D-pad up / down"},
  {"Windage", "Left / Right", "D-pad left / right"},
  {"Fire", "{fire}"},
  {"Hold breath", "{breath} (hold)"},
  {"Zoom out / in", "{zoomout} / {zoomin}"},
  {"Rangefinder", "{a} or R", "{a}"},
  {"Reset (press twice)", "{b} or Z", "{b}"},
  {"Weather meter", "{x}"},
  {"Calculator / card", "{y}"},
  {"Debrief / target list", "{select}"},
  {"Pause", "{start} or P", "{start}"},
}

local menus = {
  {"Navigate", "{move}"},
  {"Select", "{a} or R", "{a}"},
  {"Back", "{b} or Z", "{b}"},
  {"Title  /  Quick Play", "{x}"},
  {"Title  /  Resume save", "{y}"},
  {"Campaign  /  Road map", "{select}"},
  {"Settings  /  Change page", "{zoomout} / {zoomin}"},
  {"Settings  /  Handheld", "{select} or {x}"},
  {"Pause  /  Controls", "{select}"},
}

if not require("src.modes").all then
  for i = #menus, 1, -1 do if menus[i][1]:find("Quick Play") then table.remove(menus, i) end end
end

function Controls.draw(r)
  local shortcuts = r.pause.shortcuts
  local rows = shortcuts and menus or gameplay
  UI.landscape(r.venue.id, 320, 0)
  G.setFont(F.medium)
  G.setColor(UI.muted)
  G.print(shortcuts and "PAUSED    /    2 OF 2" or "PAUSED    /    1 OF 2", 24, 10)
  G.setFont(F.title)
  G.setColor(UI.ink)
  G.print(shortcuts and "Menu shortcuts" or "Game controls", 23, 29)
  G.setFont(F.medium)
  G.setColor(UI.muted)
  G.print("ACTION", 30, 80)
  G.setColor(UI.gold)
  G.print("KEYBOARD", 274, 80)
  G.setColor(UI.mint)
  G.print("GAMEPAD", 466, 80)

  local height = shortcuts and 35 or 25
  G.setFont(F.menu)
  for i, row in ipairs(rows) do
    local y = 100 + (i - 1) * height
    if i % 2 == 1 then
      G.setColor(UI.panel)
      G.rectangle("fill", 16, y, 608, height, 4)
    end
    local line = y + math.floor((height - F.menu:getHeight()) / 2)
    G.setColor(UI.ink)
    G.print(row[1], 30, line)
    G.setColor(UI.gold)
    G.print(I.prompt_for("keys", row[2]), 274, line)
    G.setColor(UI.mint)
    G.print(I.prompt_for("pad", row[3] or row[2]), 466, line)
  end
  UI.footer("{b} Back to pause", shortcuts and "Left / right    Game controls" or "Left / right    Menu shortcuts")
end

return Controls
