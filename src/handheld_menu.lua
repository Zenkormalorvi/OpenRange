-- Handheld settings stay reachable from all three existing Settings tabs.
local I = require("src.input")
local A = require("src.audio")
local F = require("src.fonts")
local UI = require("src.guide")
local G = love.graphics
local M = {}

local rows = {
  { "Face buttons", "Check the printed buttons or use left / right to select the Retro or Modern layout in muOS." },
  { "Remap buttons", "Choose new controls for the eight face and shoulder buttons. Start, Select and the D-pad stay fixed." },
  { "Left dead zone", "Left / right adjusts the quiet area. Increase it if the stick moves while resting." },
  { "Right dead zone", "Left / right adjusts the quiet area. Choose the smallest value that stops drift." },
  { "Center sticks", "Rest the handheld on a flat surface. Release both sticks, then start calibration." },
  { "Vibration", "Short feedback pulses on supported controllers. Turn on to test." },
  { "HUD", "Compact keeps the view clear. Detailed shows more information during play." },
  { "Music", "Switch the soundtrack on or off. Volume also controls sound effects." },
  { "Reset controls", "Restore the original button layout, stick settings and vibration. Other settings stay the same." },
}
local actions = { "Confirm", "Back", "Tools", "Help", "Previous / zoom out", "Next / zoom in", "Hold", "Primary action" }
local axes = { "lx", "ly", "rx", "ry" }
local function click() A.play("click", 0.4) end

-- Require a quiet sample on both sticks. Never overwrite a previous
-- calibration on movement, cancellation or disconnection.
local function sample(self, h, dt)
  local p = h.sample
  if I.pressed("b") or I.pressed("start") then h.sample = nil; return end
  for _, k in ipairs(axes) do
    local v = I.raw[k]
    if not I.connected() or math.abs(v) > 0.25 or (p.n > 0 and math.abs(v - p[k] / p.n) > 0.06) then
      h.sample, h.note = nil, "Calibration stopped. Check the controller and release both sticks."
      return
    end
    p[k] = p[k] + v
  end
  p.n, p.t = p.n + 1, p.t + dt
  if p.t >= 0.75 then
    for _, k in ipairs(axes) do self.app.settings.controller[k] = p[k] / p.n end
    h.sample, h.note = nil, "Both sticks centered. Move each stick to check the live display."
    click()
  end
end

local function bind(h, dir)
  local action = I.actions[h.sel]
  local next_button = I.button
  if dir then
    local old = I.binding(action)
    for i, button in ipairs(I.buttons) do
      if old == button then next_button = I.buttons[(i - 1 + dir) % #I.buttons + 1]; break end
    end
  end
  if I.rebind(action, next_button) then h.capture = nil; click() end
end

-- Learn the two muOS layouts from the printed caps, even if SDL has
-- reversed both button pairs. Leave mismatched controllers unchanged.
local function check_layout(self, h)
  if I.pressed("start") or (I.pressed("b") and not I.button) then
    h.check = nil
  elseif I.raw_button then
    if h.check == "first" and (I.raw_button == "a" or I.raw_button == "b") then
      h.check = I.raw_button
      return
    end
    if (h.check == "a" and I.raw_button == "x") or (h.check == "b" and I.raw_button == "y") then
      self.app.settings.controller.modern = h.check == "b"
      self.app:apply_settings()
      h.note = "Layout matched. The diagram now follows the printed face buttons."
      click()
    else
      h.note = "Unrecognized pair. Try the check again or use Remap buttons."
    end
    h.check = nil
  end
end

function M.update(self, dt)
  local h, s = self.handheld, self.app.settings
  local c = s.controller
  if h.sample then return sample(self, h, dt) end
  if h.check then return check_layout(self, h) end
  if h.capture then
    if I.pressed("start") or (I.pressed("b") and not I.button) then h.capture = nil
    elseif I.button then bind(h) end
    return
  end
  if I.pressed("b") or I.pressed("start") then
    if h.confirm then h.confirm = nil
    elseif h.map then h.map, h.sel = nil, 2
    else self.handheld = nil end
    click()
    return
  end
  local step = I.pressed("down") and 1 or (I.pressed("up") and -1)
  if step then
    h.sel = (h.sel - 1 + step) % (h.map and #actions or #rows) + 1
    h.note, h.confirm = nil, nil
    click()
    return
  end
  local dir = I.pressed("right") and 1 or (I.pressed("left") and -1)
  local ok = I.pressed("a")
  if not (ok or dir) then return end
  h.note = nil
  if h.map then
    if dir then bind(h, dir)
    elseif ok then h.capture = true end
    return
  end
  if h.sel == 1 then
    if dir then c.modern = not c.modern
    elseif I.connected() then h.check = "first"
    else h.note = "Connect a controller to start the check or use left / right to select the layout." end
  elseif h.sel == 2 then h.map, h.sel = true, 1
  elseif h.sel == 3 or h.sel == 4 then
    local k = h.sel == 3 and "left" or "right"
    if ok and c[k] == 40 then c[k] = 0
    else c[k] = math.max(0, math.min(40, c[k] + (dir or 1))) end
  elseif h.sel == 5 and ok then
    if I.connected() then h.sample = { n = 0, t = 0, lx = 0, ly = 0, rx = 0, ry = 0 }
    else h.note = "Connect a gamepad to center its sticks." end
  elseif h.sel == 6 then
    if I.has_vibration() then
      c.vibration = not c.vibration
      if c.vibration and not I.vibrate() then
        c.vibration, h.note = false, "This controller could not play the vibration test."
      end
    else h.note = "The active controller does not report vibration support." end
  elseif h.sel == 7 then s.hud = s.hud == "compact" and "detailed" or "compact"
  elseif h.sel == 8 then s.music = not s.music
  elseif h.sel == 9 and ok then
    if not h.confirm then h.confirm = true; return end
    s.controller, s.swap_ab = {}, false
    h.confirm, h.note = nil, "Original controls restored."
  else return end
  self.app:apply_settings()
  click()
end

local function text(font, color, label, x, y, width, align)
  G.setFont(font)
  G.setColor(color)
  if width then G.printf(label, x, y, width, align or "center")
  else G.print(label, x, y) end
end

local function draw_stick(x, label, dx, dy, dead)
  local y = 177
  text(F.medium, UI.muted, label, x - 46, y - 63, 92)
  G.setColor(UI.bg)
  G.circle("fill", x, y, 38)
  G.setColor(UI.line)
  G.circle("line", x, y, 38)
  G.line(x - 36, y, x + 36, y)
  G.line(x, y - 36, x, y + 36)
  if dead > 0 then G.setColor(UI.gold); G.circle("line", x, y, 0.38 * dead) end
  G.setColor(UI.mint)
  G.circle("fill", x + 34 * dx, y + 34 * dy, 4)
end

local function button(id, x, y, selected)
  local held = I.button_down(id)
  G.setColor(held and UI.mint or UI.dark)
  G.rectangle("fill", x - 17, y - 14, 34, 28, 7)
  if selected == id then
    G.setColor(UI.gold)
    G.rectangle("line", x - 18, y - 15, 36, 30, 7)
  end
  text(F.menu, held and UI.dark or UI.ink, I.labels[id], x - 17, y - 10, 34)
end

local function monitor(c, selected)
  G.setColor(UI.panel)
  G.rectangle("fill", 380, 83, 240, 282, 8)
  text(F.menu, I.connected() and UI.mint or UI.muted, I.connected() and "Live controller" or "No gamepad", 380, 89, 240)
  draw_stick(442, "LEFT", I.stick.lx, I.stick.ly, c.left)
  draw_stick(558, "RIGHT", I.stick.rx, I.stick.ry, c.right)
  button("leftshoulder", 409, 248, selected)
  button("rightshoulder", 591, 248, selected)
  button("triggerleft", 409, 283, selected)
  button("triggerright", 591, 283, selected)
  button("x", 500, 242, selected)
  button("y", 462, 275, selected)
  button("a", 538, 275, selected)
  button("b", 500, 308, selected)
  text(F.medium, UI.muted, I.prompt("{a} Confirm    /    {b} Back"), 380, 336, 240)
end

function M.draw(self)
  local h, s = self.handheld, self.app.settings
  local c = s.controller
  UI.banner("desert", h.map and "Button mapping" or "Handheld", "OPEN RANGE    /    SETTINGS")
  G.setColor(UI.bg)
  G.rectangle("fill", 0, 78, 640, 402)
  local values = {
    c.modern and "Modern" or "Retro", "Open", c.left .. "%", c.right .. "%",
    h.sample and "Sampling" or "Start", I.has_vibration() and (c.vibration and "On" or "Off") or "Unavailable",
    s.hud == "compact" and "Compact" or "Detailed", s.music and "On" or "Off", h.confirm and "Confirm" or "Reset",
  }
  local selected = h.map and I.binding(I.actions[h.sel])
  monitor(c, selected)
  for i = 1, h.map and #actions or #rows do
    local y = 84 + (i - 1) * (h.map and 35 or 31)
    local on = i == h.sel
    local name = h.map and actions[i] or rows[i][1]
    local value = h.map and I.labels[I.binding(I.actions[i])] or values[i]
    if on then
      G.setColor(UI.gold)
      G.rectangle("fill", 20, y, 346, 29, 4)
      if h.capture then value = "Press..." end
    end
    text(F.menu, on and UI.dark or UI.ink, name, 30, y + 5)
    text(F.menu, on and UI.dark or UI.mint, value, 224, y + 5, 130, "right")
  end
  G.setColor(UI.line)
  G.rectangle("fill", 20, 372, 600, 1)
  local help, primary = h.note or rows[h.sel][2], "{a} Change"
  if h.map then
    help = "Assign a face or shoulder button. The two actions swap places. The diagram highlights the current button."
    primary = "{a} Assign"
  elseif h.sel == 1 then primary = "{a} Check layout"
  elseif h.sel == 2 then primary = "{a} Open"
  elseif h.sel == 5 then primary = "{a} Center"
  elseif h.sel == 9 then primary = "{a} Reset" end
  if h.sample then
    help, primary = "Keep both sticks still until the dots settle.", "{b} Cancel"
  elseif h.check then
    help = h.check == "first" and "Step 1 of 2. Press the button marked A on your handheld." or "Step 2 of 2. Press the button marked X on your handheld."
    primary = "{start} Cancel"
  elseif h.capture then
    help, primary = "Press a face or shoulder button. Start or Esc cancels.", "{start} Cancel"
  elseif h.confirm then
    help, primary = "Reset controls, including the Swap A/B setting?", "{a} Confirm reset"
  end
  text(F.menu, UI.muted, help, 24, 378, 592, "left")
  if h.capture or h.sample or h.check then UI.footer(primary)
  elseif h.confirm then UI.footer(primary, "{b} Cancel")
  else UI.footer(primary, "{b} Back", h.map and "Left / right to swap" or "Up / down to browse") end
end

return M
