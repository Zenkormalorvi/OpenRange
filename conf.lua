function love.conf(t)
  t.identity = "openrange"
  t.version = "11.4"
  local ok, V = pcall(require, "src.version")
  t.window.title = "Open Range" .. (ok and type(V) == "table" and (" v" .. V.number) or "")
  t.window.width = 640
  t.window.height = 480
  t.window.resizable = true
  t.window.vsync = 1
  t.modules.physics = false
  t.modules.video = false
  t.modules.touch = false
  t.accelerometerjoystick = false
end
