-- src/input.lua: gamepad (SDL game controller names) and keyboard, as
-- actions with edge detection and key repeat.
local I = {}

-- Gamepad button -> action. "a"/"b" are swapped by settings.swap_ab.
local PAD = {
  dpup = "up", dpdown = "down", dpleft = "left", dpright = "right",
  a = "a", b = "b", x = "x", y = "y",
  leftshoulder = "zoomout", rightshoulder = "zoomin",
  back = "select", start = "start", guide = "start",
  leftstick = "breath", rightstick = "x",
}
local KEYS = {
  up = "up", down = "down", left = "left", right = "right",
  ["return"] = "a", space = "fire", escape = "start", backspace = "b",
  r = "a", f = "x", g = "y", z = "b", tab = "select", p = "start",
  q = "zoomout", e = "zoomin", lshift = "breath", rshift = "breath",
}

local down = {}      -- action -> true while held
local pressed = {}   -- action -> true for one frame
local repeat_t = {}  -- action -> time until next repeat
local REPEATS = { up = true, down = true, left = true, right = true }

I.swap_ab = false
I.stick = { lx = 0, ly = 0, rx = 0, ry = 0 }
I.last_device = "pad"

local pad_labels = { a = "A", b = "B", x = "X", y = "Y", select = "Select", start = "Start",
  move = "D-pad", zoomout = "L1", zoomin = "R1" }
local key_labels = { a = "Enter", b = "Backspace", x = "F", y = "G", select = "Tab", start = "Esc",
  move = "Arrows", zoomout = "Q", zoomin = "E" }

function I.detect_device()
  I.last_device = "keys"
  for _, stick in ipairs(love.joystick and love.joystick.getJoysticks() or {}) do
    if stick:isGamepad() then I.last_device = "pad"; return end
  end
end

local function act(a)
  if I.swap_ab then
    if a == "a" then return "b" elseif a == "b" then return "a" end
  end
  return a
end

-- Mark control names explicitly so zone names, equipment and player text stay literal.
function I.prompt(template)
  return (template:gsub("{(%l+)}", function(action)
    if I.last_device == "keys" then return key_labels[action] end
    return pad_labels[act(action)]
  end))
end

local function press(a)
  if not a then return end
  if not down[a] then pressed[a] = true end
  down[a] = true
  repeat_t[a] = 0.32
end
local function release(a)
  if not a then return end
  down[a] = nil
  repeat_t[a] = nil
end

function I.gamepadpressed(_, button)
  I.last_device = "pad"
  press(act(PAD[button]))
end
function I.gamepadreleased(_, button)
  release(act(PAD[button]))
end
function I.keypressed(key)
  I.last_device = "keys"
  press(KEYS[key])
end
function I.keyreleased(key)
  release(KEYS[key])
end

local function deadzone(v)
  if math.abs(v) < 0.15 then return 0 end
  return (v - (v > 0 and 0.15 or -0.15)) / 0.85
end

local trig = { fire = false, breath = false }

function I.update(dt)
  -- Repeats for held directions.
  for a in pairs(REPEATS) do
    if down[a] and repeat_t[a] then
      repeat_t[a] = repeat_t[a] - dt
      if repeat_t[a] <= 0 then
        pressed[a] = true
        repeat_t[a] = 0.07
      end
    end
  end
  local lx, ly, rx, ry = 0, 0, 0, 0
  local fire, breath = false, false
  local js = love.joystick and love.joystick.getJoysticks() or {}
  for _, j in ipairs(js) do
    if j:isGamepad() then
      lx = lx + deadzone(j:getGamepadAxis("leftx"))
      ly = ly + deadzone(j:getGamepadAxis("lefty"))
      rx = rx + deadzone(j:getGamepadAxis("rightx"))
      ry = ry + deadzone(j:getGamepadAxis("righty"))
      if j:getGamepadAxis("triggerright") > 0.5 then fire = true end
      if j:getGamepadAxis("triggerleft") > 0.5 then breath = true end
    end
  end
  if lx ~= 0 or ly ~= 0 or rx ~= 0 or ry ~= 0 or fire or breath then I.last_device = "pad" end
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
  -- Analog triggers as buttons.
  if fire and not trig.fire then press("fire") elseif not fire and trig.fire then release("fire") end
  if breath and not trig.breath then press("breath") elseif not breath and trig.breath then release("breath") end
  trig.fire, trig.breath = fire, breath
end

function I.pressed(a) return pressed[a] == true end
function I.down(a) return down[a] == true end
function I.consume(a) pressed[a] = nil end
function I.end_frame()
  for k in pairs(pressed) do pressed[k] = nil end
end
function I.reset()
  for k in pairs(down) do down[k] = nil end
  for k in pairs(pressed) do pressed[k] = nil end
end

-- For headless tests.
I._press, I._release = press, release

return I
