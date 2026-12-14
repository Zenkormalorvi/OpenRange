-- Run from the repository root with texlua or luajit.
local H = require("src.daily_history")
local U = require("src.util")
local function roundtrip(d)
  return H.sanitize(assert(U.deserialize(U.serialize(d))))
end

-- Calendar arithmetic must not depend on this machine's clock, time zone,
-- daylight-saving setting or Unix timestamp limits.
local time, date = os.time, os.date
os.time = function() return 1234567 end
os.date = function() error("date math must use the supplied key") end
for today, yesterday in pairs({
  ["19700115"] = "19700114", ["19700101"] = "19691231", ["20260101"] = "20251231",
  ["20240301"] = "20240229", ["20240229"] = "20240228", ["20230301"] = "20230228",
  ["19000301"] = "19000228", ["20000301"] = "20000229", ["21000301"] = "21000228",
  ["20250501"] = "20250430", ["20250310"] = "20250309", ["20251103"] = "20251102",
}) do
  assert(H.previous(today) == yesterday, today)
  local d = {}
  H.record(d, yesterday, 0)
  assert(H.streak(d, today) == 1)
  H.record(d, today, 2)
  assert(H.streak(d, today) == 2 and H.streak(d, yesterday) == 0)
end
assert(H.previous("00010101") == nil and H.previous(nil) == nil)
os.time, os.date = time, date

-- A v0.23 profile can have a best without the earlier attempts. Even a
-- zero best makes a repeat ineligible for a second first-play award.
local a, b, c = "19700115", "19700116", "19700117"
local legacy = { best = { [a] = 0, [b] = 21 }, attempts = { [b] = 4 }, last = b, streak = 20 }
local before = U.serialize(legacy)
local d = H.sanitize(legacy)
local rows = H.rows(d)
assert(#rows == 2 and rows[1].key == b and rows[2].key == a)
assert(rows[1].best == 21 and rows[1].latest == 4 and table.concat(rows[1].scores) == "4")
assert(rows[2].best == 0 and rows[2].latest == nil and #rows[2].scores == 0)
rows[1].scores[1] = 40
assert(d.runs[b][1] == 4 and U.serialize(legacy) == before)
local previous, prior, accepted = H.record(d, b, 0)
assert(accepted == true and previous == 4 and prior == 21 and d.best[b] == 21 and d.attempts[b] == 0)
previous, prior = H.record(d, b, 23)
assert(previous == 0 and prior == 21 and d.streak == 20 and d.best[b] == 23)
previous, prior, accepted = H.record(d, c, 0)
assert(accepted == true and previous == nil and prior == nil and d.streak == 21)
assert(H.streak(d, "19700118") == 21 and H.streak(d, "19700119") == 0)
previous, prior = H.record(d, c, 0)
assert(previous == 0 and prior == 0 and #d.runs[c] == 2 and d.streak == 21)
assert(U.serialize(roundtrip(d)) == U.serialize(d))
previous, prior = H.record(legacy, a, 9)
assert(previous == nil and prior == 0 and table.concat(legacy.runs[a]) == "9")

-- Restore valid entries independently, including sparse run lists and
-- legacy latest values newer than the saved list. Ignore numeric dates.
local repaired = H.sanitize({
  best = { [a] = -4, [b] = {}, [c] = 1, [19700115] = 99, ["20250229"] = 9 },
  attempts = { [a] = 3, [b] = "17", [c] = 9, ["20250230"] = 9 },
  runs = { [a] = false, [b] = { [1] = 5, [3] = 0, [4] = 0/0, [6] = 1/0, [7] = 100001,
    [9] = "11", [0] = 88, [2.5] = 44, [1000000000] = 2 }, [c] = { 8, 12, 6 } },
  streak = "77", last = "bogus",
})
assert(#H.rows(repaired) == 3 and repaired.best[a] == 3 and repaired.attempts[a] == 3)
assert(repaired.best[b] == 5 and repaired.attempts[b] == 2 and table.concat(repaired.runs[b], ",") == "5,0,2")
assert(repaired.best[c] == 12 and table.concat(repaired.runs[c], ",") == "8,12,6,9")
assert(H.streak(repaired, c) == 0 and U.serialize(roundtrip(repaired)) == U.serialize(repaired))
assert(#H.rows(false) == 0 and #H.rows(H.sanitize(nil)) == 0)
assert(#H.rows({ best = true, attempts = 3, runs = "bad" }) == 0)
before = U.serialize(repaired)
for _, key in ipairs({ false, 19700115, {}, "", "00000000", "20240230", "20250431", "20251301",
  "20260001", "20260100", "20250229", "1970115", "19700115x", "1970-01-15", "1970AA15" }) do
  assert(H.previous(key) == nil and H.streak(repaired, key) == 0)
  assert(select(3, H.record(repaired, key, 15)) == false)
end
for _, bad in ipairs({ -1, "8", 0/0, 1/0, {}, false, 2.5, 100001 }) do
  assert(select(3, H.record(repaired, c, bad)) == false)
end
assert(U.serialize(repaired) == before)

-- Resetting the two streak fields leaves earlier history intact. Keep
-- the most recent played dates, even when separated by unplayed weeks.
d.last, d.streak = nil, nil
H.record(d, "20260101", 1)
H.record(d, "20260102", 7)
assert(d.streak == 2 and d.best[c] == 0)
H.record(d, "20260104", 0)
assert(d.streak == 1)
for i = 5, 20 do H.record(d, string.format("202601%02d", i), i) end
local key = "20260120"
assert(d.streak == 17 and not d.best["20260106"] and not d.runs[c] and not d.attempts[b])
for i = 1, 10 do H.record(d, key, i) end
d = roundtrip(d)
rows = H.rows(d)
assert(#rows == 14 and rows[1].key == key and rows[14].key == "20260107")
assert(d.best[key] == 20 and d.attempts[key] == 10 and table.concat(d.runs[key], ",") == "3,4,5,6,7,8,9,10")
assert(H.streak(d, "20260121") == 17 and H.streak(d, "20260122") == 0)
assert(H.streak(d, "19700115") == 0)
before = U.serialize(d)
assert(select(3, H.record(d, "19700115", 17)) == false)
assert(select(3, H.record(d, "20260106", 17)) == false)
assert(U.serialize(d) == before, "out-of-window scores altered saved progress")
previous, prior, accepted = H.record(d, "20260107", 8)
assert(accepted and previous == 7 and prior == 7 and #H.rows(d) == 14)
print("Daily history checks passed")
