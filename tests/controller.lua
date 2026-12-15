-- Run with texlua or Lua 5.3. All inputs are virtual, including analog L2/R2.
local pads, motors = {}, {}
local function new_pad()
  local pad = { axes = {} }
  function pad:isGamepad() return true end
  function pad:getGamepadAxis(k) return self.axes[k] or 0 end
  function pad:isVibrationSupported() return true end
  function pad:setVibration(left, right, duration)
    motors[#motors + 1] = {left, right, duration}
    return true
  end
  pads[#pads + 1] = pad
  return pad
end
love = { graphics = {}, joystick = {getJoysticks = function() return pads end} }
local I = require("src.input")
local Menu = require("src.menu")
local U = require("src.util")
local pad = new_pad()
local app = {settings = {swap_ab=false, controller={}, hud="compact", music=true}}
function app:apply_settings() I.configure(self.settings) end
local scene = Menu.new(app, "settings")
local function step(n)
  for _ = 1, n or 1 do
    I.update(1/30)
    scene:update(1/30)
    I.end_frame()
  end
end
local function press(button)
  I.gamepadpressed(pad, button); step()
  I.gamepadreleased(pad, button); step()
end
local function key(k)
  I.keypressed(k); step(); I.keyreleased(k); step()
end

I.detect_device()
app:apply_settings()
scene.sel = 15
press("a")
assert(app.settings.swap_ab and not I.down("a"), "remap while held must release the old action")
assert(I.prompt("{a}/{b}") == "B/A")
press("b")
assert(not app.settings.swap_ab and not I.down("a"), "next confirm works immediately")
press("x")
local h = assert(scene.handheld)
press("a"); press("b"); press("y")
assert(app.settings.controller.modern and I.prompt("{a}/{b}/{x}/{y}") == "A/B/X/Y")
I.gamepadpressed(pad, "b")
assert(I.pressed("a") and I.button_down("a"))
I.gamepadreleased(pad, "b"); I.end_frame()
press("b"); press("a"); press("y")
assert(app.settings.controller.modern and not h.check, "inconsistent test leaves prior layout alone")
press("a")
assert(not scene.handheld)
press("back")
h = assert(scene.handheld, "Select opens Handheld regardless of the face layout")
press("dpleft")
assert(not app.settings.controller.modern)

press("dpdown"); press("a"); press("a"); press("x")
assert(I.prompt("{a} / {x}") == "X / A", "prompts must follow the physical button")
press("x"); press("start")
assert(not h.capture and h.map and I.prompt("{a}") == "X", "Start cancels assignment")
press("x"); pad.axes.triggerright = 1; step()
assert(I.prompt("{a} / {fire}") == "R2 / X")
pad.axes.triggerright = 0; step()
assert(not I.down("fire") and not I.down("a"))
key("right")
assert(I.prompt("{a}/{b}/{x}/{fire}") == "Enter/Backspace/F/Space")
key("left")
local restored = U.deserialize(U.serialize(app.settings))
I.configure(restored)
I.last_device = "pad"
assert(I.prompt("{a}") == "R2")
app:apply_settings()
press("b")
assert(h.sel == 2 and not h.map)
press("dpdown"); press("dpleft")
assert(app.settings.controller.left == 14 and app.settings.controller.right == 15)
press("dpdown"); press("dpright")
pad.axes.leftx, pad.axes.rightx = 0.15, 0.15
step()
assert(I.stick.lx > 0 and I.stick.rx == 0)
press("dpdown"); key("return"); step(30)
assert(not h.sample and math.abs(app.settings.controller.lx - 0.15) < 1e-6)
assert(I.stick.lx == 0 and I.stick.rx == 0)
pad.axes.leftx = 0.9
key("return"); step(30)
assert(not h.sample and math.abs(app.settings.controller.lx - 0.15) < 1e-6)
assert(not I.vibrate() and #motors == 0)
press("dpdown"); key("return")
assert(app.settings.controller.vibration and #motors == 1)
assert(I.vibrate(0.3, 0.06) and motors[2][1] == 0.3 and motors[2][3] == 0.06)
pad.setVibration = function() error("removed") end
assert(not I.vibrate())
press("dpdown"); key("return"); press("dpdown"); key("return")
assert(app.settings.hud == "detailed" and not app.settings.music)
press("dpdown"); key("return"); key("return")
assert(app.settings.controller.lx == 0 and app.settings.controller.left == 15)
assert(app.settings.hud == "detailed" and not app.settings.music)
press("b")
assert(not scene.handheld and scene.sel == 15 and I.prompt("{a}") == "A")

-- Never combine stick positions. Preserve keyboard ownership if a gamepad
-- releases the same action, and release a disconnected pad's buttons.
local other = new_pad()
other.axes.leftx = -0.9
step()
assert(I.stick.lx > 0)
I.keypressed("f")
I.gamepadpressed(other, "x"); I.update(1/30)
assert(I.stick.lx < 0 and I.down("x"))
pads = {pad}; I.update(1/30)
assert(I.stick.lx > 0 and I.down("x"))
I.keyreleased("f")
assert(not I.down("x"))
pads = {}; I.update(1/30)
assert(not I.connected() and not I.has_vibration() and I.stick.lx == 0)
I.configure({controller={map={a="b", b="b"}, left=99, right="bad", lx=0.5}})
I.last_device = "pad"
assert(I.prompt("{a}/{b}") == "A/B")
print("Controller checks passed")
