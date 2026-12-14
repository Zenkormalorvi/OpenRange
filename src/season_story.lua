-- Read the scorecard as it stands. The selected rival can change after
-- every event, so compare the same two people throughout their history.
local Season = require("src.season")
local Story = {}

-- Spoken by the rival. A lead is relative to the player, not the field.
local lines = {
  voss = {
    opener = "First entry in the notebook. Five to go.",
    level = "Same points. Now the fine print matters.",
    draw = "Same score. The gap holds.",
    passed_you = "Check the order again. I'm above you.",
    passed_me = "I had us the other way round yesterday.",
    gaining = "I can see the gap shrinking in my notes.",
    losing = "You're closer. I preferred the old numbers.",
    ahead = "A little more room on my side of the ledger.",
    behind = "I need a sharper pencil to keep up with you.",
    halfway = "Halfway. Time to check my sums.",
    streak = "I've seen enough to call that a streak.",
    last = "One blank line left in my notebook.",
    final_win = "The totals are in. I edged you out.",
    final_loss = "I counted twice. You finished ahead of me.",
    final_level = "Even on points. The tiebreak settled it.",
  },
  calloway = {
    opener = "Give me till lunch to settle in.",
    level = "Level on points. Pass me my glasses.",
    draw = "Same score? Well, I'll buy the coffee.",
    passed_you = "Excuse me. That's my old seat up there.",
    passed_me = "Well now. Who let you by?",
    gaining = "I'm getting closer. Save me a chair.",
    losing = "You're catching me. So much for a quiet day.",
    ahead = "Still got a little spring in these knees.",
    behind = "Keep that up and I'll have to skip lunch.",
    halfway = "Halfway already? I just sat down.",
    streak = "That streak's worth a slice of pie.",
    last = "One to go. I've seen a few of these.",
    final_win = "I got you this year. Coffee's on me.",
    final_loss = "You got the better of me this year.",
    final_level = "A whole season and we need a tiebreak!",
  },
  hartigan = {
    opener = "First step. Plenty of stairs left.",
    level = "Same rung on points. Mind the tiebreak.",
    draw = "Step for step that time.",
    passed_you = "I got past you. Nice view from here.",
    passed_me = "You went right past me on the stairs.",
    gaining = "Hear those footsteps? I'm getting closer.",
    losing = "I can hear you coming up behind me.",
    ahead = "That's a bit more daylight between us.",
    behind = "You're taking those steps two at a time.",
    halfway = "Halfway up. Good place to catch my breath.",
    streak = "Another one the same way. Quite a run.",
    last = "Last flight of stairs. See you up top.",
    final_win = "I made it a little higher than you.",
    final_loss = "You climbed higher. Good going.",
    final_level = "Same height on points. Out comes the tape.",
  },
  reyes = {
    opener = "Now you've seen me on exactly one day.",
    level = "A tie on points! Who writes this stuff?",
    draw = "Same score! Did we rehearse that?",
    passed_you = "Plot twist! I'm ahead of you.",
    passed_me = "Hang on. You just stole my scene.",
    gaining = "I'm closing in. Start the music.",
    losing = "You're closing in. I do love a good chase.",
    ahead = "Look at that. A little room to dance!",
    behind = "You're pulling away. Where's my lucky hat?",
    halfway = "Halfway! Anyone want an intermission?",
    streak = "What a streak! Somebody change the script!",
    last = "One last act. Make it a good one!",
    final_win = "I'll take a bow. I finished ahead of you!",
    final_loss = "You beat me to the curtain call. Bravo!",
    final_level = "A tiebreak! Now that's an ending.",
  },
  sandoval = {
    opener = "My first opener. Is it always this loud?",
    level = "We're even on points. How do ties work?",
    draw = "I got the same score as you!",
    passed_you = "Wait, is that my name above yours?",
    passed_me = "You got past me. I'm taking notes.",
    gaining = "I'm catching up. I think it's clicking.",
    losing = "You're catching up. Okay, deep breath.",
    ahead = "I gave myself a little room there!",
    behind = "How do you make that look so easy?",
    halfway = "Half a season already. It went by so fast.",
    streak = "How long can a streak like this last?",
    last = "One left. My folks came to watch.",
    final_win = "I finished ahead of you! I have to call home.",
    final_loss = "You beat me. Same time next year?",
    final_level = "We finished level on points! What a season.",
  },
}

local function position(rows, index)
  for rank, row in ipairs(rows) do if row.i == index then return rank end end
end

local function moment(s, story)
  local n = #s.results
  if Season.over(s) then
    if story.gap == 0 then return "final_level" end
    return story.gap < 0 and "final_win" or "final_loss"
  end
  if story.gap == 0 then return "level" end
  if n == 1 then return "opener" end
  if story.form[n] == "T" then return "draw" end
  local previous = Season.standings(s, n - 1)
  local was_ahead = position(previous, 0) < position(previous, story.index)
  local ahead = story.place < story.rank
  if was_ahead ~= ahead then return ahead and "passed_me" or "passed_you" end
  if n == #Season.EVENTS - 1 then return "last" end
  if ahead and story.form[n] == "L" then return "gaining" end
  if not ahead and story.form[n] == "W" then return "losing" end
  if n * 2 == #Season.EVENTS then return "halfway" end
  if n >= 3 and story.form[n] == story.form[n-1] and story.form[n] == story.form[n-2] then return "streak" end
  return ahead and "behind" or "ahead"
end

function Story.snapshot(s, index)
  if not s or #s.results == 0 or (index and not Season.RIVALS[index]) then return end
  local rows = Season.standings(s)
  local place = position(rows, 0)
  local rank = index and position(rows, index) or (place == 1 and 2 or place - 1)
  local you, them = rows[place], rows[rank]
  local places = Season.places(s.results[#s.results])
  local story = {
    index = them.i, rival = Season.RIVALS[them.i], you = you, them = them,
    place = place, rank = rank, gap = you.pts - them.pts,
    your_place = places[0], their_place = places[them.i], earned = Season.POINTS[places[0]],
    wins = 0, losses = 0, ties = 0, form = {},
  }
  -- Tied events share a place. Tied championship points still have an
  -- order from Season.standings. Identify what settled it for this pair.
  if story.gap == 0 then
    story.tiebreak = you.wins ~= them.wins and "wins" or (you.total ~= them.total and "total" or "player")
  end
  for k, result in ipairs(s.results) do
    local score = result.r[them.i]
    if result.you > score then
      story.form[k], story.wins = "W", story.wins + 1
    elseif result.you < score then
      story.form[k], story.losses = "L", story.losses + 1
    else
      story.form[k], story.ties = "T", story.ties + 1
    end
  end
  story.quote = lines[story.rival.id][moment(s, story)]
  return story
end

return Story
