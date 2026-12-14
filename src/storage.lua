-- LÖVE has no portable rename. Before replacing a save, verify that a
-- known-good generation exists in the other file. Both keep the old format.
local U = require("src.util")
local Storage = {}
Storage.__index = Storage

function Storage.new(path, label, valid)
  return setmetatable({ path = path, label = label, valid = valid, blocked = true }, Storage)
end

-- nil means missing, false means invalid. The third result distinguishes
-- an I/O error from bytes we've read and know are damaged.
local function read(path, valid)
  local ok, info = pcall(love.filesystem.getInfo, path)
  if not ok then return false, nil, true end
  if not info then return nil end
  local success, raw = pcall(love.filesystem.read, path)
  if not success or type(raw) ~= "string" then return false, nil, true end
  local data = U.deserialize(raw)
  if type(data) ~= "table" or not valid(data) then return false end
  return raw, data
end

function Storage:load()
  local primary, current, read_error = read(self.path, self.valid)
  local backup, previous, backup_error = read(self.path .. ".bak", self.valid)
  self.primary, self.backup = primary, backup
  -- A transient failure might hide a newer save. Leave both copies in place
  -- until a clean restart, even when the other copy can be played.
  self.blocked = read_error or backup_error or
    (not (current or previous) and (primary == false or backup == false))
  self.recovered = not current and previous ~= nil
  self.failed = false
  return current or previous
end

local function write(path, raw)
  local fs = love.filesystem
  local ok, written = pcall(fs.write, path, raw)
  if not ok or not written then return false end
  local success, bytes = pcall(fs.read, path)
  return success and bytes == raw and raw or false
end

function Storage:save(value)
  if self.blocked then return false end
  self.failed = true
  local ok, raw = pcall(U.serialize, value)
  if not ok then return false end
  local changed = raw ~= self.primary
  if changed then
    local data = U.deserialize(raw)
    if type(data) ~= "table" or not self.valid(data) then return false end
  end
  -- A first save seeds both copies. On recovery or retry the backup may
  -- be the only good copy, so never rotate damaged bytes over it.
  local safe = self.primary or self.backup or raw
  if not self.backup or (changed and safe ~= self.backup) then
    self.backup = write(self.path .. ".bak", safe)
    if not self.backup then return false end
  end
  if changed then self.primary = write(self.path, raw) end
  self.failed = not self.primary
  return not self.failed
end

function Storage.notice(profile, log)
  if profile.blocked and log.blocked then return "Profile and logbook unreadable. Saving disabled.", true end
  for _, slot in ipairs({ profile, log }) do
    if slot.blocked then return slot.label .. " unreadable. Saving disabled for this file.", true end
    if slot.failed then return slot.label .. " not saved. Check the SD card.", true end
  end
  if profile.recovered and log.recovered then return "Profile and logbook restored from backups.", false end
  if profile.recovered then return "Profile restored from backup.", false end
  if log.recovered then return "Logbook restored from backup.", false end
  return nil, false
end

return Storage
