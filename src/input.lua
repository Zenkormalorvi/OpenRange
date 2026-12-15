-- Input actions shared by the keyboard, SDL controller and on-screen prompts.
local I = {}
local PAD = {
  dpup = "up", dpdown = "down", dpleft = "left", dpright = "right",
  back = "select", start = "start", guide = "start",
  leftstick = "breath", rightstick = "x",
}
local KEYS = {
  up = "up", down = "down", left = "left", right = "right",
  ["return"] = "a", space = "fire", escape = "start", backspace = "b",
  r = "a", f = "x", g = "y", z = "b", tab = "select", p = "start",
  q = "zoomout", e = "zoomin", lshift = "breath", rshift = "breath",
}
-- The order is also the factory action-to-button pairing. Keep the D-pad,
-- Start and Select fixed so a bad remap always has an escape route.
I.actions = { "a", "b", "x", "y", "zoomout", "zoomin", "breath", "fire" }
I.buttons = { "a", "b", "x", "y", "leftshoulder", "rightshoulder", "triggerleft", "triggerright" }
I.labels = { a = "A", b = "B", x = "X", y = "Y", select = "Select", start = "Start",
  move = "D-pad", leftshoulder = "L1", rightshoulder = "R1", triggerleft = "L2", triggerright = "R2" }
local key_labels = { a = "Enter", b = "Backspace", x = "F", y = "G", select = "Tab", start = "Esc",
  move = "Arrows", zoomout = "Q", zoomin = "E", breath = "Shift", fire = "Space" }
local modern = { a = "b", b = "a", x = "y", y = "x" }

local down, pressed, repeat_t = {}, {}, {}
local REPEATS = { up = true, down = true, left = true, right = true }
local pad_held, key_held, triggers = {}, {}, {}
local active, options
I.stick = { lx = 0, ly = 0, rx = 0, ry = 0 }
I.raw = { lx = 0, ly = 0, rx = 0, ry = 0 }
I.last_device = "pad"

local function number(value, lo, hi, fallback)
  if type(value) == "number" and value >= lo and value <= hi then return value end
  return fallback
end

-- Saved bindings must form a permutation. A damaged binding cannot lock
-- the player out of Settings, and old profiles keep their A/B preference.
function I.configure(settings)
  local c = type(settings.controller) == "table" and settings.controller or {}
  local map, used = {}, {}
  local good = type(c.map) == "table"
  for _, button in ipairs(I.buttons) do
    local action = good and c.map[button]
    if not action or used[action] then good = false; break end
    map[button], used[action] = action, true
  end
  for _, action in ipairs(I.actions) do if not used[action] then good = false end end
  if not good then
    for n, button in ipairs(I.buttons) do map[button] = I.actions[n] end
  end
  options = {
    map = map, modern = c.modern == true, vibration = c.vibration == true,
    left = math.floor(number(c.left, 0, 40, 15)), right = math.floor(number(c.right, 0, 40, 15)),
    lx = number(c.lx, -0.25, 0.25, 0), ly = number(c.ly, -0.25, 0.25, 0),
    rx = number(c.rx, -0.25, 0.25, 0), ry = number(c.ry, -0.25, 0.25, 0),
  }
  settings.controller, I.swap_ab = options, settings.swap_ab == true
end
I.configure({})

local function act(a)
  if I.swap_ab then
    if a == "a" then return "b" elseif a == "b" then return "a" end
  end
  return a
end

-- Physical labels on the handheld stay the same when muOS changes the
-- SDL face-button order. Swap A/B is a separate menu preference.
local function physical(button)
  return (options.modern and modern[button]) or button
end

function I.binding(action)
  local wanted = act(action)
  for _, button in ipairs(I.buttons) do
    if options.map[button] == wanted then return button end
  end
  return action
end

function I.rebind(action, button)
  local map, old = options.map, I.binding(action)
  if not map[old] or not map[button] then return false end
  map[old], map[button] = map[button], map[old]
  return true
end

function I.prompt_for(device, template)
  return (template:gsub("{(%l+)}", function(action)
    if device == "keys" then return key_labels[action] end
    return I.labels[I.binding(action)]
  end))
end

function I.prompt(template)
  return I.prompt_for(I.last_device, template)
end

local function press(a)
  if not a then return end
  if not down[a] then pressed[a] = true end
  down[a] = (down[a] or 0) + 1
  repeat_t[a] = 0.32
end
local function release(a)
  if not down[a] then return end
  if down[a] > 1 then down[a] = down[a] - 1; return end
  down[a], repeat_t[a] = nil, nil
end

local function select_pad(j)
  if active == j then return end
  for button, a in pairs(pad_held) do release(a); pad_held[button] = nil end
  triggers = {}
  active = j
end

function I.detect_device()
  for _, j in ipairs(love.joystick and love.joystick.getJoysticks() or {}) do
    if j:isGamepad() then select_pad(j); I.last_device = "pad"; return end
  end
  select_pad(nil)
  I.last_device = "keys"
end

function I.connected() return active ~= nil end
function I.has_vibration()
  if not active or not active.setVibration or not active.isVibrationSupported then return false end
  local ok, supported = pcall(active.isVibrationSupported, active)
  return ok and supported == true
end
function I.vibrate(strength, seconds)
  if not options.vibration or not I.has_vibration() then return false end
  local power = number(strength, 0, 1, 0.4)
  local ok, result = pcall(active.setVibration, active, power, power, number(seconds, 0.01, 1, 0.08))
  return ok and result == true
end

function I.gamepadpressed(j, button)
  if j then select_pad(j) end
  if pad_held[button] then return end
  I.last_device = "pad"
  local b = physical(button)
  local a = PAD[b] or act(options.map[b])
  if a then
    -- Remember the original action even if this press changes the layout.
    pad_held[button] = a
    if options.map[b] then I.button, I.raw_button = b, button end
    press(a)
  end
end
function I.gamepadreleased(j, button)
  if j and j ~= active then return end
  release(pad_held[button])
  pad_held[button] = nil
end
function I.button_down(button) return pad_held[physical(button)] ~= nil end
function I.keypressed(key)
  I.last_device = "keys"
  if key_held[key] then return end
  key_held[key] = KEYS[key]
  press(KEYS[key])
end
function I.keyreleased(key)
  release(key_held[key])
  key_held[key] = nil
end

local function center(v, offset)
  return (v - offset) / (v < offset and 1 + offset or 1 - offset)
end

-- Circular dead zones keep both axes quiet near rest without swallowing
-- small sideways changes while the stick is already moving.
local function stick(x, y, ox, oy, percent)
  local dx, dy = center(x, ox), center(y, oy)
  local r, dead = math.sqrt(dx * dx + dy * dy), percent / 100
  if r <= dead then return 0, 0 end
  local scale = (math.min(1, r) - dead) / ((1 - dead) * r)
  return dx * scale, dy * scale
end

local function trigger(j, button)
  local value = j and j:getGamepadAxis(button) or 0
  if value > 0.55 and not triggers[button] then
    triggers[button] = true
    I.gamepadpressed(j, button)
  elseif value < 0.35 and triggers[button] then
    triggers[button] = nil
    I.gamepadreleased(j, button)
  end
end

function I.update(dt)
  for a in pairs(REPEATS) do
    if down[a] and repeat_t[a] then
      repeat_t[a] = repeat_t[a] - dt
      if repeat_t[a] <= 0 then
        pressed[a] = true
        repeat_t[a] = 0.07
      end
    end
  end
  -- An external pad takes over on its first button press. Never add two
  -- controllers' axes together. Fall back to another pad after disconnect.
  local js = love.joystick and love.joystick.getJoysticks() or {}
  local first, found
  for _, j in ipairs(js) do
    if j:isGamepad() then
      first = first or j
      if j == active then found = true; break end
    end
  end
  if not found and active ~= first then
    select_pad(first)
    I.last_device = first and "pad" or "keys"
  end
  local j, raw = active, I.raw
  raw.lx, raw.ly = j and j:getGamepadAxis("leftx") or 0, j and j:getGamepadAxis("lefty") or 0
  raw.rx, raw.ry = j and j:getGamepadAxis("rightx") or 0, j and j:getGamepadAxis("righty") or 0
  local lx, ly = stick(raw.lx, raw.ly, options.lx, options.ly, options.left)
  local rx, ry = stick(raw.rx, raw.ry, options.rx, options.ry, options.right)
  if lx ~= 0 or ly ~= 0 or rx ~= 0 or ry ~= 0 then I.last_device = "pad" end
  trigger(j, "triggerleft")
  trigger(j, "triggerright")
  local kd = love.keyboard and love.keyboard.isDown
  if kd then
    if kd("a") then lx = lx - 1 end
    if kd("d") then lx = lx + 1 end
    if kd("w") then ly = ly - 1 end
    if kd("s") then ly = ly + 1 end
    if kd("j") then rx = rx - 1 end
    if kd("l") then rx = rx + 1 end
    if kd("i") then ry = ry - 1 end
    if kd("k") then ry = ry + 1 end
  end
  I.stick.lx, I.stick.ly, I.stick.rx, I.stick.ry = lx, ly, rx, ry
end

function I.pressed(a) return pressed[a] == true end
function I.down(a) return down[a] ~= nil end
function I.consume(a) pressed[a] = nil end
function I.end_frame()
  for k in pairs(pressed) do pressed[k] = nil end
  I.button, I.raw_button = nil, nil
end
function I.reset()
  I.end_frame()
  for _, t in ipairs({down, repeat_t, pad_held, key_held}) do
    for k in pairs(t) do t[k] = nil end
  end
  -- Do not restart a held trigger when the scene changes.
  I.stick.lx, I.stick.ly, I.stick.rx, I.stick.ry = 0, 0, 0, 0
end

I._press, I._release = press, release
return I
