-- One local score per mission. A chapter is a group of four events.
-- The first mark is the required result. Silver and gold are optional.
local U = require("src.util")
local D = require("src.data")
local C = {}
C.chapters = { "First Steps", "Canyon", "High Country", "Finals" }
C.missions = {
  { name="First Day", mode="range", venue="prairie", marks={1,3,5},
    goal="Hit T1",
    tip="No timer. Finish when T1 counts or keep playing for medals. {start} lets you finish later.",
    visit="settings", topic="Your controls",
    note="Use {move} to move, {a} to select and {b} to go back. In Settings you can swap A and B, lower scenery detail or turn on the performance display." },
  { name="Ten Rounds", mode="drill", venue="prairie", marks={0,3,6},
    goal="Complete 10 hits",
    tip="Your first aimed shot, step by step. Then nine more. Retry until each hit counts. First-try hits earn points.",
    visit="practice", topic="Every long shot",
    note="Put the crosshair on the target and press {a} to measure. Press {y} for the calculator, {a} to set the scope and {b} to close it. Hold {breath}, fire, then correct with the D-pad." },
  { name="On the Clock", mode="stage", venue="prairie", marks={0,10,30},
    goal="Finish the stage",
    tip="Your first timer. Six targets, near to far. Miss and try again until time runs out. Any score clears.",
    visit="practice", topic="Practice without a clock",
    note="Range Day has no timer and no score to beat. Every rifle is open from the start. Pick one, choose a venue and stay as long as you like." },
  { name="Prairie Open", mode="match", venue="prairie", marks={10,20,60},
    tip="Your first qualifying score. All five stages count toward one total.",
    visit="records", topic="Career and badges",
    note="Career points raise your rank and unlock Range Day venues. Campaign events open in order. Visit Records to see your badges and career totals." },

  { name="Crossing Fire", mode="challenge", challenge="crossing", venue="canyon", marks={8,16,24}, max=32,
    info="Four hits on the walker at 800 yd, and he will not wait. Three earn a badge.",
    tip="Borrow the 6mm Dasher for a walking target. Aim ahead of him, and lead more the farther he is.",
    visit="logbook", topic="Learning from a miss",
    note="After a shot, press {select} for the debrief. It splits the miss into your hold, the wind, the target's walk and more, so you know what to change." },
  { name="Off the Map", mode="field", venue="canyon", marks={5,10,15},
    tip="Field Stage gives you fewer assists. Reach the goal in one short event.",
    visit="practice", topic="Judging distance",
    note="You get three rangefinder readings and a DOPE card, but no calculator. Save the readings for the far plates. Bigger drops need a better range." },
  { name="Zone Control", mode="challenge", challenge="zones", venue="canyon", marks={9,13,17},
    tip="The clock runs for just one stage. Your score and the challenge badge are separate.",
    visit="records", topic="Challenge badges",
    note="Some missions also carry a badge. Three hits in the A zone earn this one. Your campaign score can improve on every replay." },
  { name="Canyon Classic", mode="match", venue="canyon", marks={20,35,75},
    tip="Double the Prairie Open goal. Five stages, a walking target and plates up on the far wall.",
    visit="practice", topic="Reading the wind",
    note="Flags show the wind where they stand. At high zoom, shimmer rising straight up means calm air. Lying almost flat means a strong wind. Compare near and far." },

  { name="Three Stages", mode="prs", venue="prairie", marks={3,6,9},
    tip="Three timed stages, shot off props. Each hit is worth one point.",
    visit="settings", topic="Find your settings",
    note="Use {zoomout} and {zoomin} in Settings to change pages. You can pause a mission and open Settings without losing your place. Try low scenery detail for a lighter draw on the handheld." },
  { name="No Meter", mode="challenge", challenge="nometer", venue="prairie", marks={18,26,36}, max=36,
    info="No weather meter, and the wind will turn. Read the flags and the mirage. Three hits earn a badge.",
    tip="Your weather meter stays home and the wind turns part way through. Trust the flags.",
    visit="practice", topic="When the wind turns",
    note="A gust front crosses the range a zone at a time. Flags at one end change before the rest. When they swing, wait for them all to settle, then work out your hold again." },
  { name="Ridge Circuit", mode="prs", venue="alpine", marks={4,7,10},
    tip="Keep a total across three stages. Every hit counts for one point.",
    visit="practice", topic="Steady off the props",
    note="Wait a few seconds after you reach a prop for the rifle to settle, then hold your breath with {breath}. If the bubble leans, so does your shot. Range Day lets you try kneeling and standing from the pause menu." },
  { name="Summit Cup", mode="match", venue="alpine", marks={30,45,95},
    tip="Your third five-stage match. Steep ground, thin air and small plates.",
    visit="practice", topic="Shooting up and down",
    note="A bullet drops less than you expect on a steep shot, uphill or down. The steeper the angle, the less you dial. If in doubt, watch where your first round lands." },

  { name="Thin Air", mode="season", event=4, venue="alpine", marks={3,5,6},
    goal="Place in the top four",
    tip="Score points against five rivals. Ties share a place.",
    visit="records", topic="Meet your rivals",
    note="All five shoot your rifle at your targets in your weather. They also get the same wobble and plate settings, so easier settings help them too." },
  { name="Two Miles", mode="challenge", challenge="twomiles", venue="desert", marks={25,50,75}, max=75, seq={7,7,7},
    info="Three hits on the 2,500 yd gong. Each is worth 25 points, and the first earns a badge.",
    tip="Meet the .50 BMG. Ring the farthest gong in the game: 25 points a hit.",
    visit="practice", topic="The very long shot",
    note="The bullet needs about four seconds to get there, so a small wind mistake grows large. Wait for a steady wind, and use each miss to correct the next shot." },
  { name="Mojave Heat", mode="season", event=5, venue="desert", marks={4,5,6},
    goal="Reach the podium",
    tip="Earn points and finish third or better.",
    visit="logbook", topic="Six shooters, one podium",
    note="The highest score wins and equal scores share the better place. You need at least one point to place. Rivals score the same way you do." },
  { name="Desert Open", mode="match", venue="desert", rifle="50bmg", marks={140,190,225},
    tip="Five stages with the .50 BMG. The far gong pays most. Reach 140 to finish the campaign.",
    visit="records", topic="After the finish",
    note="Return to improve a bronze or silver, or take any rifle to Range Day and see how far it will go. Replays keep every unlocked mission." },
}

local formats = { range="Range Day", stage="Timed stage", match="Match", field="Field Stage",
  drill="Wind Drill", challenge="Challenge", prs="PRS course", season="Head to head" }
for i, m in ipairs(C.missions) do
  m.chapter = math.ceil(i / 4)
  m.format = formats[m.mode]
  m.goal = m.goal or ("Score " .. m.marks[1] .. " points")
end

function C.grade(m, score)
  if score then
    for n = 3, 1, -1 do if score >= m.marks[n] then return n end end
  end
  return 0
end

-- Reject gaps, out-of-order unlocks and invalid values. No save field is
-- needed until a player actually posts a campaign result.
local limits = { season=6, prs=18, drill=13, challenge=24 }
local function limit(m) return m.max or limits[m.mode] end

-- Missions that became a different event in version 2 of the campaign, with
-- the score that used to clear them. A cleared one stays cleared, at bronze.
C.VERSION = 2
local changed = { [5]=8, [10]=10, [14]=6, [16]=60 }
function C.migrate(career)
  local best = career.campaign
  if career.campaign_v == C.VERSION or type(best) ~= "table" then return end
  for i, needed in pairs(changed) do
    if type(best[i]) == "number" then
      best[i] = best[i] >= needed and C.missions[i].marks[1] or 0
    end
  end
  career.campaign_v = C.VERSION
end

function C.sanitize(value)
  if type(value) ~= "table" then return end
  local out = {}
  for i, m in ipairs(C.missions) do
    if not U.valid_score(value[i], limit(m)) then break end
    out[i] = value[i]
    if C.grade(m, out[i]) == 0 then break end
  end
  if out[1] ~= nil then return out end
end

function C.venue(m) return m.venue end

-- The rifle a mission hands you.
function C.rifle(m)
  return D.rifle_by_id(m.rifle or (m.challenge and D.challenge_by_id(m.challenge).rifle) or "308")
end

function C.status(app)
  local best = app.career.campaign or {}
  local total, done, gold = #C.missions, 0, 0
  for i, m in ipairs(C.missions) do
    local grade = C.grade(m, best[i])
    if grade == 0 then break end
    done = i
    if grade == 3 then gold = gold + 1 end
  end
  local index = math.min(done + 1, total)
  local m = C.missions[index]
  return { current=index, done=done, total=total, gold=gold, complete=done==total,
    name=m.name, venue=C.venue(m, app),
    chapter=C.chapters[m.chapter] }
end

-- The career payout belongs to the event. Campaign only retains its best
-- score, including an unsuccessful attempt at the current mission.
function C.record(app, index, score)
  local m, before = C.missions[index], C.status(app)
  if not m or index > before.current or not U.valid_score(score, limit(m)) then return end
  local best = app.career.campaign or {}
  local previous = best[index]
  best[index] = math.max(previous or 0, score)
  app.career.campaign, app.career.campaign_v = best, C.VERSION
  local grade = C.grade(m, score)
  local fresh = grade > 0 and index > before.done
  return { index=index, score=score, previous=previous, best=best[index], grade=grade,
    fresh=fresh, chapter=fresh and index % 4 == 0, final=fresh and index == before.total,
    status=C.status(app) }
end

return C
