-- Each invitation is a friendly side challenge. A silver or gold at any
-- stop counts once for its host, including medals in pre-map profiles.
local C = require("src.campaign")
local Season = require("src.season")
local Modes = require("src.modes")
local Story = {}

local stops = {
  {"calloway", "Pull up a chair, rookie. First round of coffee's on me."},
  {"sandoval", "My first year too. Want to compare scores?"},
  {"reyes", "One stage, one clock. They've given us top billing."},
  {"voss", "Prairie Open. Five stages. Put your name next to mine."},
  {"calloway", "That fella never stands still. Lead him and lunch is on me."},
  {"hartigan", "Turn off at the red cliffs. I'll save you a spot."},
  {"sandoval", "I made the cut! Meet me in the canyon?"},
  {"voss", "I've got a table for two on the train north. Qualify to join me."},
  {"hartigan", "Three stages before the climb. Coming along?"},
  {"calloway", "No gadgets today, kid. Just you and the flags."},
  {"reyes", "A full house on the ridge. Give them a show!"},
  {"hartigan", "Last climb before finals. I'll see you at the summit."},
  {"sandoval", "Made it to finals together. Now we're rivals!"},
  {"reyes", "Two miles and a gong. Ring it and they'll hear it in town!"},
  {"voss", "Six of us. One more podium before the Open."},
  {"calloway", "Remember that coffee? Win this one and I'll buy the pot."},
}
-- In order: missed the goal, qualified, matched the invitation, then gold.
local replies = {
  calloway = {
    "Sit a spell. I'll save your place.",
    "That medal looks good on you, kid.",
    "Silver! Make that two slices of pie.",
    "Gold! Wait till the folks at home hear about this.",
  },
  sandoval = {
    "I've had days like that. Rematch?",
    "We're getting somewhere!",
    "That was my goal too. Better get busy.",
    "Hold that gold up. My folks want a picture!",
  },
  reyes = {
    "The audience wants an encore. So do I.",
    "Take a bow. You earned it.",
    "Silver in the spotlight. Nice finish!",
    "Gold! Somebody call the papers!",
  },
  hartigan = {
    "Same time tomorrow? I'll be here.",
    "One step closer to the top.",
    "Look who's catching up. I like a good race.",
    "Top step! Save some room for me up there.",
  },
  voss = {
    "I'll leave the next line in my book blank for you.",
    "Your name's in the ledger now.",
    "Silver. I'll be keeping an eye on you.",
    "I've underlined that score twice.",
  },
}

local headlines = {
  [1] = "New face at Prairie Flats earns first medal",
  [4] = "Prairie qualifier joins the Canyon tour",
  [8] = "Canyon crowd sends qualifier north",
  [12] = "Summit Cup seals a place in the finals",
  [16] = "Desert Open caps a four-chapter run",
}

function Story.card(app, index, receipt)
  local host, quote = stops[index][1], stops[index][2]
  local card = { silver=0, total=0, wins=0, losses=0, ties=0 }
  local best = app.career.campaign or {}
  for i,stop in ipairs(stops) do
    if stop[1] == host then
      card.total = card.total + 1
      if C.grade(C.missions[i],best[i]) >= 2 then card.silver = card.silver + 1 end
    end
  end
  local season = Modes.all and app.career.season
  for id, rival in ipairs(Season.RIVALS) do
    if rival.id == host then
      card.rival = rival
      for _,event in ipairs(season and season.results or {}) do
        local key = event.you > event.r[id] and "wins" or event.you < event.r[id] and "losses" or "ties"
        card[key] = card[key]+1
      end
      break
    end
  end
  if receipt then
    if receipt.fresh then card.headline = headlines[index] end
    quote = replies[host][receipt.grade+1]
    if receipt.final then quote = "We made it, kid. Coffee for the whole clubhouse!"
    elseif card.silver == card.total and receipt.grade >= 2 and
      C.grade(C.missions[index],receipt.previous)<2 then
      quote = "You cleared every silver challenge I set. Well played!"
    end
  elseif best[index] ~= nil then
    local grade = C.grade(C.missions[index],best[index])
    if grade == 3 then quote = "You've got gold here. Fancy a victory lap?"
    elseif grade == 2 then quote = "You met my challenge. How about gold next?"
    elseif grade == 1 then quote = "Bronze secured. Come back for my silver challenge."
    else quote = replies[host][1] end
  elseif C.missions[index].event and card.wins+card.losses+card.ties > 0 then
    if card.wins > card.losses then quote = "You lead our Season series. Time for a rematch!"
    elseif card.losses > card.wins then quote = "I lead our Season series. Think you can beat me here?"
    else quote = "We're level in the Season. Let's have a friendly here." end
  end
  card.quote = quote
  return card
end

return Story
