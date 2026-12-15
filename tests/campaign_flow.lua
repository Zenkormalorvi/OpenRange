-- Drive the regular menu, completion and save paths with synthetic results.
return function(app, capture, step, press)
  local C, U = require("src.campaign"), require("src.util")
  local Season = require("src.season")
  local D = require("src.data")
  local originalMatches = U.serialize(D.matches)
  local day = "20280229"
  function app:daily_key() return day end
  local function key(k)
    love.keypressed(k); step(1); love.keyreleased(k); step(1)
  end
  local function at(i)
    assert(app.scene.screen=="campaign" and app.scene.index==i, "expected mission "..i)
  end
  local function pause_exit()
    press("start"); press("dpup"); assert(app.scene.pause.sel==#app.scene:pause_items()); press("a")
  end
  local function finish(score, rivals)
    local event=app.scene
    local run, m=event.campaign, event.match
    if event.mode=="range" then
      event.hits=score
      pause_exit()
    elseif event.drill then
      event.drill.state,event.drill.points="done",score
      press("a")
    else
      if rivals then event.rivals=rivals end
      for k=1,#m.stages do
        assert(m.state=="brief" and m.i==k)
        press("a"); assert(m.state=="live")
        local stages=#m.stages
        m.stage_points=math.floor(score/stages)+(k<=score%stages and 1 or 0)
        if event.challenge and score==24 then m.stage_gongs=3 end
        event:end_stage("complete")
        press("a")
      end
    end
    local result=app.scene
    assert(result.screen=="campaign_result" and result.index==run.index)
    local points = app:points()
    if m then event:finish_match() end
    assert(result==app.scene and points==app:points(),"duplicate finish changed results")
    return result.receipt
  end

  -- A fresh profile has zero medals even with an unrelated Season in progress.
  assert(require("src.title_menu").items[app.scene.sel]=="Campaign" and not app.career.campaign)
  app:new_season(app.settings.rifle)
  app:record_season(app.career.season,1,16,{20,17,16,8,3})
  local season = U.serialize(app.career.season)
  local settings = U.serialize(app.settings)
  key("return"); at(1)
  capture("campaign_first")
  key("right"); at(5)
  key("return"); at(1)
  press("dpup"); at(16)
  press("y"); at(1)
  press("a"); assert(app.scene.mode=="range")
  pause_exit(); at(1)
  assert(app.career.campaign==nil,"unplayed mission must stay open")

  -- Open every optional side visit on the way through the route.
  local pages = { "settings","logbook","daily","records","postcards","workshop","challenges","daily",
    "settings","workshop","versus","postcards","season","daily","season","records" }
  for i,m in ipairs(C.missions) do
    at(i)
    assert(C.status(app).done==i-1)
    press("x"); assert(app.scene.guide)
    capture("campaign_guide"..i)
    press("a")
    assert(app.scene.screen==pages[i], "wrong guide activity for "..i)
    if i==3 or i==8 or i==14 then assert(app.scene.tab==(i==3 and 2 or 3)) end
    love.draw()
    press("b")
    at(i)
    assert(not app.campaign_visit and C.status(app).done==i-1)
    press("a")
    local event=app.scene
    assert(event.mode==m.mode and event.campaign.index==i)
    if i==2 or i==4 or i==8 or m.mode=="field" or m.event then
      local seq = event.drill and event.drill.seq or event.match.stages[1].seq
      if i==2 then
        assert(#seq==10 and event:called_target().n==2, "First Day should lead to T2")
        assert(seq[2]==3 and seq[3]==4, "Ten Rounds should continue to T3 and T4")
      elseif i==4 then
        assert(table.concat(seq,",")=="1,2,3,4,5", "Prairie Open should introduce T1 through T5 in order")
      else
        assert(seq[1]==1 and seq[2]==2, "Start with the nearest pair in "..m.name)
      end
      local previous, seen = 0, {}
      for _,n in ipairs(seq) do
        local t = event.world.targets[n]
        assert(t.dist>=previous, "distance went backwards in "..m.name)
        assert(t.kind~="popper" or not seen[n], "repeated a reactive target")
        previous,seen[n]=t.dist,true
      end
    end
    if i==3 then
      assert(event.daily_key==day)
      day="20280301"
    elseif i==4 then
      press("b"); at(i); press("a")
      local miss=finish(9)
      assert(not miss.fresh and miss.grade==0 and C.status(app).done==3)
      capture("campaign_retry")
      press("a")
    elseif m.event then
      assert(event.season~=app.career.season and event.event==m.event and #event.rivals==5)
      press("a"); pause_exit(); at(i)
      assert(U.serialize(app.career.season)==season)
      press("a")
      local miss=finish(0,{0,0,0,0,0})
      assert(not miss.fresh and miss.grade==0 and C.status(app).done==i-1)
      press("a")
    end
    local score=m.event and 20 or (i==5 and 24 or m.marks[1])
    local rivals = i==13 and {24,23,22,20,18} or (i==15 and {30,22,20,19,18})
    local result=finish(score,rivals)
    assert(result.fresh and result.grade>=1 and result.final==(i==16))
    assert(C.status(app).done==i and U.serialize(app.career.season)==season)
    if m.event then assert(result.place==(i==13 and 4 or 3) and result.cutoff==20) end
    capture("campaign_finish"..i)
    if i==3 then
      assert(app.career.daily.best["20280229"]==0 and not app.career.daily.best[day])
      local earned=app:points()
      press("x")
      assert(app.scene.daily_key=="20280229")
      assert(not finish(15).fresh and app:points()==earned)
    elseif i==5 then
      assert(app.career.badges.ch_gongs)
      local earned=app:points()
      press("x"); assert(not finish(24).fresh and app:points()==earned)
    end
    press("a")
    if i==3 or i==5 then at(i); press("y") end
    at(math.min(i+1,#C.missions))
    if i%4==0 then
      press("b"); assert(app.scene.screen=="title")
      app:load_save(); app:go_title()
      assert(C.status(app).done==i)
      press("a"); at(math.min(i+1,#C.missions))
    end
  end
  assert(C.status(app).complete and not app.career.titles and U.serialize(app.settings)==settings)
  assert(U.serialize(app.career.season)==season)
  press("a")
  assert(finish(0).grade==0 and C.status(app).complete)
  assert(U.serialize(D.matches)==originalMatches, "Campaign changed the standalone matches")
  press("b"); at(16)
  app.settings.swap_ab=true; app:apply_settings()
  press("a"); assert(app.scene.screen=="title")
  press("b"); at(16)
  press("b"); assert(app.scene.campaign.index==16)
  press("a"); at(16)
  print("All 16 campaign missions, visits, replays and save checks passed")
end
