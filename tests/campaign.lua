-- Standalone checks of difficulty, saved progress and replay behavior.
local C = require("src.campaign")
local U = require("src.util")
local D = require("src.data")
local Season = require("src.season")
local app = { career={points=0, badges={}}, daily_key=function() return "20280229" end }
assert(C.status(app).done==0 and C.status(app).current==1 and app.career.campaign==nil)
assert(#C.missions==16 and #C.chapters==4)
assert(not C.record(app,16,100) and not C.record(app,0,100) and not app.career.campaign)
for _,bad in ipairs({-1,math.huge,1.5,0/0,false,"5",{}}) do
  assert(not C.record(app,1,bad))
  assert(not C.sanitize({bad,4}))
end
assert(not C.sanitize(7) and not C.sanitize({}) and not C.sanitize({[2]=5}))
assert(#C.sanitize({1,14,10})==1 and #C.sanitize({1,5,10,0,24})==4)
local saved = C.sanitize({1,0,0,20,24,10,12,25,19})
assert(#saved==8 and saved[2]==0 and saved[3]==0)
local last, medals = {}, {}
for i,m in ipairs(C.missions) do
  assert(m.chapter==math.ceil(i/4) and C.chapters[m.chapter])
  assert(m.tip and m.goal and m.visit and m.note and m.topic)
  assert(D.venue_by_id(C.venue(m,app)).id==C.venue(m,app))
  if m.challenge then assert(D.challenge_by_id(m.challenge).venue==m.venue) end
  if m.event then assert(Season.EVENTS[m.event].venue==m.venue and not Season.EVENTS[m.event].prs) end
  assert(m.marks[1]<m.marks[2] and m.marks[2]<m.marks[3])
  if last[m.mode] then assert(last[m.mode]<m.marks[1],"difficulty should rise in "..m.mode) end
  last[m.mode]=m.marks[1]
  assert(C.status(app).current==i)
  if m.marks[1]>0 then
    local miss = C.record(app,i,m.marks[1]-1)
    assert(miss.grade==0 and not miss.fresh and C.status(app).done==i-1)
    assert(not C.record(app,i+1,5))
  end
  for tier,score in ipairs(m.marks) do
    local r=assert(C.record(app,i,score))
    assert(r.grade==tier and r.best==score and r.fresh==(tier==1))
    assert(r.chapter==(tier==1 and i%4==0) and r.final==(tier==1 and i==16))
    assert(C.status(app).done==i and C.status(app).complete==(i==16))
    local copy=C.sanitize(U.deserialize(U.serialize(app.career.campaign)))
    assert(#copy==i and copy[i]==score)
  end
  medals[i]=m.marks[3]
  local replay=C.record(app,i,0)
  assert(not replay.fresh and replay.previous==medals[i] and replay.best==medals[i])
  assert(C.status(app).done==i)
end
local final=C.status(app)
assert(final.complete and final.current==16 and final.gold==16 and app.career.points==0)
for i=1,16 do
  assert(not C.record(app,i,0).fresh)
  assert(C.status(app).done==16 and C.status(app).gold==16)
end
assert(U.serialize(C.sanitize(app.career.campaign))==U.serialize(medals))
print("Campaign progression checks passed")
