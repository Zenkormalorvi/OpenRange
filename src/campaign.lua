-- One local score per mission. A chapter is a group of four events.
-- The first mark is the required result. Silver and gold are optional.
local U = require("src.util")
local D = require("src.data")
local C = {}
C.chapters = { "First Steps", "Canyon", "High Country", "Finals" }
C.missions = {
  { name="First Day", mode="range", venue="prairie", marks={1,3,5},
    goal="Hit T1",
    tip="No timer. Once T1 counts, press {start} and choose Finish mission. Stay for extra hits to earn medals.",
    visit="settings", topic="Your controls",
    note="Use {move} to move, {a} to select and {b} to go back. In Settings you can swap A and B, lower scenery detail or turn on the performance display." },
  { name="Ten Rounds", mode="drill", venue="prairie", marks={0,3,6},
    goal="Complete 10 hits",
    tip="Start at T2. Retry until each hit counts. First-try hits earn points. Some plates repeat.",
    visit="logbook", topic="Reading your Logbook",
    note="The Logbook saves recent results, newest first. Scroll with up and down to compare entries from different sessions. Your campaign medals stay on the mission list." },
  { name="Daily Debut", mode="daily", marks={0,10,20},
    goal="Finish today's Daily",
    tip="One short event, shared by everyone today. Finish it solo. Any score counts.",
    visit="history", topic="Daily history",
    note="Each date has its own best score and up to eight recent results. Only the first score that day earns career points. Finish on seven consecutive dates to earn a badge." },
  { name="Prairie Open", mode="match", venue="prairie", marks={10,20,35},
    tip="Your first qualifying score. All five stages count toward one total.",
    visit="records", topic="Career and badges",
    note="Career points raise your rank and unlock free play venues. Campaign events open in order. Visit Records to see your badges and career totals." },

  { name="First Stamp", mode="challenge", challenge="gongs", venue="prairie", marks={8,16,24},
    tip="The campaign has a score goal. The full challenge goal also earns a postcard stamp.",
    visit="postcards", topic="Collecting postcards",
    note="Collect three stamps at a venue to earn its postcard. In Clubhouse, open Postcard Collection and press {x} on a collected card to set your title landscape." },
  { name="Off the Map", mode="field", venue="canyon", marks={5,10,15},
    tip="Field Stage gives you fewer assists. Reach the goal in one short event.",
    visit="workshop", topic="The Workshop",
    note="The Clubhouse keeps your saved creations, budget and Workshop goals. You can browse without buying anything. Campaign entries are provided and use none of your budget." },
  { name="Zone Control", mode="challenge", challenge="zones", venue="canyon", marks={9,13,17},
    tip="The clock runs for just one stage. Your score and the challenge badge are separate.",
    visit="challenges", topic="Challenge badges",
    note="Each named challenge has its own objective. Clearing it earns a badge and a one-time reward. Your campaign score can improve on every replay." },
  { name="Canyon Classic", mode="match", venue="canyon", marks={20,35,50},
    tip="Double the Prairie Open goal. This score also qualifies for the Canyon Classic stamp.",
    visit="cup", topic="Share a Local Cup",
    note="Two players can share one handheld. Alternate who starts and reveal both scores together. Two wins clinch the cup. Cup results stay separate from both careers." },

  { name="Three Stages", mode="prs", venue="prairie", marks={3,6,9},
    tip="A PRS course has three timed stages. Each scoring play is worth one point.",
    visit="settings", topic="Find your settings",
    note="Use {zoomout} and {zoomin} in Settings to change pages. You can pause a mission and open Settings without losing your place. Try low scenery detail for a lighter draw on the handheld." },
  { name="High Valley", mode="field", venue="alpine", marks={10,15,20},
    tip="Another short Field Stage. This time the qualifying score doubles.",
    visit="workshop", topic="Sharing and goals",
    note="The Workshop also has goal cards and share codes. You can exchange a saved design with another player offline. Neither purchases nor codes are required here." },
  { name="Ridge Circuit", mode="prs", venue="alpine", marks={4,7,10},
    tip="Keep a total across three stages. Four points earn the Alpine PRS stamp.",
    visit="wifi", topic="Wi-Fi Play",
    note="Two handhelds on the same network can play together. Use the same game version on both devices. One hosts and the other joins with the four-digit code. This visit is optional." },
  { name="Summit Cup", mode="match", venue="alpine", marks={30,45,60},
    tip="Your third five-stage match. Reach 30 points for the Summit Cup stamp.",
    visit="postcards", topic="Completing a postcard",
    note="Your best scores and badges count toward postcards. Select a venue in your collection to see its three goals and which ones you have completed." },

  { name="Thin Air", mode="season", event=4, venue="alpine", marks={3,5,6},
    goal="Place in the top four",
    tip="Score points against five Season rivals. Ties share a place. Your own season stays intact.",
    visit="season", topic="Meet your rivals",
    note="These exhibitions use the Season field. In a full Season each place earns championship points. Rivals tracks your record against each competitor across six events." },
  { name="Sunset Circuit", mode="prs", venue="desert", marks={6,9,12},
    tip="Six points across three stages. That is twice your first PRS goal.",
    visit="cup", topic="A rematch with a friend",
    note="A Local Cup plays today's challenge and the two previous dates. A rematch keeps those dates. Leaving mid-cup ends it. Your campaign progress stays here." },
  { name="Mojave Heat", mode="season", event=5, venue="desert", marks={4,5,6},
    goal="Reach the podium",
    tip="Earn points and finish third or better. This exhibition leaves the Season table alone.",
    visit="standings", topic="Season standings",
    note="Season standings rank players by championship points, then wins and total score. After a final, Records keeps your last five finishes. Campaign exhibitions have their own results." },
  { name="Desert Open", mode="match", venue="desert", marks={60,80,100},
    tip="Five stages to go. Earn a postcard stamp at 40 points. Reach 60 to finish the campaign.",
    visit="records", topic="After the finish",
    note="Your best medal stays with each mission. Return to improve a bronze or silver, collect more stamps or play a full Season. Replays keep every unlocked mission." },
}

local formats = { range="Range Day", daily="Daily", match="Match", field="Field Stage",
  drill="Wind Drill", challenge="Challenge", prs="PRS course", season="Season exhibition" }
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
function C.sanitize(value)
  if type(value) ~= "table" then return end
  local out = {}
  for i, m in ipairs(C.missions) do
    if not U.valid_score(value[i], limits[m.mode]) then break end
    out[i] = value[i]
    if C.grade(m, out[i]) == 0 then break end
  end
  if out[1] ~= nil then return out end
end

function C.venue(m, app)
  if m.venue then return m.venue end
  return D.venues[tonumber(app:daily_key()) % #D.venues + 1].id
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
  if not m or index > before.current or not U.valid_score(score, limits[m.mode]) then return end
  local best = app.career.campaign or {}
  local previous = best[index]
  best[index] = math.max(previous or 0, score)
  app.career.campaign = best
  local grade = C.grade(m, score)
  local fresh = grade > 0 and index > before.done
  return { index=index, score=score, previous=previous, best=best[index], grade=grade,
    fresh=fresh, chapter=fresh and index % 4 == 0, final=fresh and index == before.total,
    status=C.status(app) }
end

return C
