-- Daily records use local calendar dates. Never subtract 24 hours from
-- a timestamp: a local day at a daylight-saving boundary can be shorter.
local U = require("src.util")
local History = {}
local DAYS, RUNS = 14, 8
local lengths = { 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 }

local function days_in_month(y, m)
  if m == 2 and y % 4 == 0 and (y % 100 ~= 0 or y % 400 == 0) then return 29 end
  return lengths[m]
end

local function date(key)
  if type(key) ~= "string" or #key ~= 8 or key:find("%D") then return end
  local y, m, d = tonumber(key:sub(1, 4)), tonumber(key:sub(5, 6)), tonumber(key:sub(7))
  if y > 0 and lengths[m] and d > 0 and d <= days_in_month(y, m) then return y, m, d end
end

function History.previous(key)
  local y, m, d = date(key)
  if not y then return nil end
  if d == 1 then
    if m == 1 then y, m = y - 1, 12 else m = m - 1 end
    if y == 0 then return nil end
    d = days_in_month(y, m)
  else
    d = d - 1
  end
  return string.format("%04d%02d%02d", y, m, d)
end

function History.streak(d, today)
  if type(d) ~= "table" or not date(today) or not date(d.last) or not U.valid_score(d.streak) then return 0 end
  if d.last == today or d.last == History.previous(today) then return d.streak end
  return 0
end

local function table_or_empty(t) return type(t) == "table" and t or {} end

-- Best scores predate attempts. A saved best proves a date was played,
-- but only a recorded attempt belongs in its list of scores.
local function read_day(key, best, latest, runs)
  if not U.valid_score(best) then best = nil end
  local indices, scores = {}, {}
  for i, v in pairs(table_or_empty(runs)) do
    if type(i) == "number" and i >= 1 and i < math.huge and i == math.floor(i) and U.valid_score(v) then
      indices[#indices + 1] = i
      best = math.max(best or 0, v)
    end
  end
  table.sort(indices)
  for i = math.max(1, #indices - RUNS + 1), #indices do scores[#scores + 1] = runs[indices[i]] end
  if U.valid_score(latest) and scores[#scores] ~= latest then
    scores[#scores + 1] = latest
    if #scores > RUNS then table.remove(scores, 1) end
    best = math.max(best or 0, latest)
  end
  if best then return { key = key, best = best, latest = scores[#scores], scores = scores } end
end

function History.rows(d)
  d = table_or_empty(d)
  local best, latest, runs = table_or_empty(d.best), table_or_empty(d.attempts), table_or_empty(d.runs)
  local seen, keys, rows = {}, {}, {}
  for _, map in ipairs({ best, latest, runs }) do
    for key in pairs(map) do
      if not seen[key] and date(key) then
        seen[key], keys[#keys + 1] = true, key
      end
    end
  end
  table.sort(keys)
  for i = #keys, 1, -1 do
    local key = keys[i]
    rows[#rows + 1] = read_day(key, best[key], latest[key], runs[key])
    if #rows == DAYS then break end
  end
  return rows
end

function History.sanitize(value)
  local d = { best = {}, attempts = {}, runs = {} }
  for _, row in ipairs(History.rows(value)) do
    d.best[row.key], d.attempts[row.key], d.runs[row.key] = row.best, row.latest, row.scores
  end
  if type(value) == "table" and d.best[value.last] then
    d.last = value.last
    d.streak = U.valid_score(value.streak) and math.max(1, value.streak) or 1
  end
  return d
end

function History.record(d, key, score)
  if type(d) ~= "table" or not date(key) or not U.valid_score(score) then return nil, nil, false end
  local saved = History.sanitize(d)
  local previous, prior_best = saved.attempts[key], saved.best[key]
  if not prior_best then
    local oldest, count = nil, 0
    for day in pairs(saved.best) do
      if not oldest or day < oldest then oldest = day end
      count = count + 1
    end
    if count == DAYS then
      -- A rolled-back clock can put today outside the retained window.
      -- Don't accept a first play that would immediately be forgotten.
      if key < oldest then return nil, nil, false end
      saved.best[oldest], saved.attempts[oldest], saved.runs[oldest] = nil, nil, nil
    end
  end
  local scores = saved.runs[key] or {}
  scores[#scores + 1] = score
  if #scores > RUNS then table.remove(scores, 1) end
  d.best, d.attempts, d.runs = saved.best, saved.attempts, saved.runs
  d.best[key], d.attempts[key], d.runs[key] = math.max(prior_best or 0, score), score, scores
  d.streak = History.streak(saved, key) + (saved.last == key and 0 or 1)
  d.last = key

  return previous, prior_best, true
end

return History
