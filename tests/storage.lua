-- texlua tests/storage.lua (or luajit tests/storage.lua) from the game root.
-- Each boot uses fresh app state but the same simulated SD card.
local U = require("src.util")
local save, log = "openrange.sav", "openrange.log"
local files, writes, fail = {}, 0, {}
love = { graphics = {}, filesystem = {
  getInfo = function(path) return files[path] and {} end,
  read = function(path)
    if fail[path] == "read" then error("SD card unavailable") end
    return files[path]
  end,
  write = function(path, raw)
    writes = writes + 1
    if fail[path] == "full" then return false, "No space" end
    if fail[path] == "exception" then error("Write failed") end
    files[path] = fail[path] == "torn" and raw:sub(1, 12) or raw
    return true
  end,
} }

local function boot()
  local app = dofile("main.lua")
  app:load_save()
  app:save_log()
  app:save() -- title screen
  return app
end

-- The old serializer's quoted strings, exponents and booleans round-trip.
local bytes = {}
for i = 0, 255 do bytes[#bytes + 1] = string.char(i) end
local input = { text = table.concat(bytes), a = { 1.25e-19, false, true, -1, {} } }
assert(U.serialize(U.deserialize(U.serialize(input))) == U.serialize(input))
assert(U.deserialize('{["text"]="a\\0001\\n\\"b\\\\"}').text == 'a\0001\n"b\\')
assert(U.deserialize("{[1]=5} garbage") == nil)
assert(U.deserialize("{[1]=false,[1]=true}") == nil)
assert(U.deserialize("{[1]=(function() return 2 end)()}") == nil)

local app = boot()
assert(files[save] == files[save .. ".bak"] and files[save] and not app.storage_notice)
local n = writes
app:save(); app:save_log(); boot()
assert(writes == n, "unchanged data rewrote a save")

-- A plain legacy profile is protected before the first upgrade write.
local legacy = U.serialize({ settings = { swap_ab = true }, scores = { old = 8 }, career = { points = 23 } })
local entries = U.serialize({ { rifle = "legacy", hit = false } })
files = { [save] = legacy, [log] = entries }
app = boot()
assert(files[save .. ".bak"] == legacy and files[log .. ".bak"] == entries)
assert(app.settings.swap_ab and app.scores.old == 8 and app:points() == 23)
assert(#app.logbook == 1 and not app.storage_error)
local before = files[save]
app.career.points = 100
fail[save .. ".bak"] = "torn"
assert(not app:save() and app.save_dirty and app.storage_error)
assert(files[save] == before, "primary must survive an incomplete backup")
fail[save .. ".bak"] = nil
assert(app:save() and not app.save_dirty and not app.storage_error)
assert(files[save .. ".bak"] == before and U.deserialize(files[save]).career.points == 100)

-- A short write can return success. Restart before a retry.
app.career.points = 500
fail[save] = "torn"
assert(not app:save() and app.storage_error and app.save_dirty)
local safe = files[save .. ".bak"]
fail[save] = nil
app = boot()
assert(app:points() == 100 and app.storage_notice and not app.storage_error)
assert(files[save] == safe and files[save .. ".bak"] == safe)
for _, damaged in ipairs({ false, "{}", '{["career"]={["points"]="oops"}}' }) do
  files[save] = damaged or nil
  app = boot()
  assert(app:points() == 100 and files[save .. ".bak"] == safe)
end

-- Failed writes stay dirty, even if a different file saves successfully.
app.logbook[2] = { rifle = "legacy", hit = true }
app.log_dirty = true
for _, why in ipairs({ "full", "exception", "torn" }) do
  fail[log] = why
  assert(not app:save_log() and app.log_dirty)
  assert(app:save() and app.storage_error and app.storage_notice:find("Logbook"))
end
fail[log] = nil
assert(app:save_log() and not app.log_dirty and not app.storage_error)
assert(#U.deserialize(files[log]) == 2)
files[log] = '{[1]={["hit"]=true}}'
app = boot()
assert(#app.logbook == 1 and files[log] == entries and app.storage_notice:find("Logbook"))

-- Repair a bad backup from the primary, with no changes to either payload.
files[log .. ".bak"] = "bad"
app = boot()
assert(not app.storage_error and files[log .. ".bak"] == entries)
assert(files[log] == entries and files[save] == safe)

-- Neither unreadable file can be replaced by defaults, even on quit.
files[save], files[save .. ".bak"] = "damaged", "also damaged"
n = writes
app = boot()
app.career.points = 7
love.quit()
assert(app.storage_error and writes == n)
assert(files[save] == "damaged" and files[save .. ".bak"] == "also damaged")
files[save], files[save .. ".bak"] = safe, nil
fail[save] = "read"
app = boot()
assert(app.storage_error and files[save] == safe and writes == n)
files[save .. ".bak"] = legacy
app = boot()
assert(app:points() == 23 and app.storage_error)
love.quit()
assert(files[save] == safe and files[save .. ".bak"] == legacy and writes == n)
fail[save] = nil
fail[save .. ".bak"] = "read"
app = boot()
assert(app:points() == 100 and app.storage_error and writes == n)
fail[save .. ".bak"] = nil
files[log], files[log .. ".bak"] = "bad", "backup"
app = boot()
app.career.points = 101
assert(app:save() and app.storage_error and app.storage_notice:find("Logbook"))
assert(U.deserialize(files[save]).career.points == 101)
assert(files[log] == "bad" and files[log .. ".bak"] == "backup")
print("Storage checks passed")
