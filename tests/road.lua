-- Walk the painted route using only normal menu buttons. The road is a
-- read-only view over the same campaign, records and Season.
return function(app,capture,step,press)
  local C = require("src.campaign")
  local U = require("src.util")
  local Menu = require("src.campaign_menu")
  local Story = require("src.campaign_story")
  local before = U.serialize(app.career)
  press("a")
  local scene = app.scene
  assert(scene.index==1 and scene.card.rival.id=="calloway" and not scene.map)
  press("back"); assert(scene.map)
  capture("road_prairie")
  press("dpleft"); assert(scene.index==16)
  press("a"); assert(app.scene==scene and scene.index==1)
  press("dpdown"); assert(scene.index==5)
  press("dpright"); assert(scene.index==6)
  press("x"); assert(scene.guide)
  press("b"); assert(scene.map and not scene.guide)
  press("b"); assert(not scene.map and scene.index==6)
  press("y"); assert(scene.index==1)
  assert(U.serialize(app.career)==before)
  press("back"); press("a"); assert(app.scene.campaign.index==1)
  app.scene:leave()

  app:new_season(app.settings.rifle)
  app:record_season(app.career.season,1,16,{20,17,16,8,3})
  local season = U.serialize(app.career.season)
  local seen = {}
  for i,m in ipairs(C.missions) do
    local card = Story.card(app,i)
    assert(card.rival and #card.quote>0 and card.silver<card.total)
    seen[card.rival.id] = true
    if i==3 then assert(card.wins==1) end
    if i==4 then assert(card.losses==1) end
    if i==6 then assert(card.ties==1) end
    if i==8 then
      app:go_campaign(i); press("back"); capture("road_midway")
    end
    local receipt = C.record(app,i,m.marks[2])
    local result = Menu.result(app,receipt)
    assert(result.card.silver==card.silver+1 and #result.card.quote>0)
    app:set_scene(result)
    step(9); love.draw()
    if i==16 then capture("road_medal") end
    press("back")
    assert(app.scene.map and app.scene.index==math.min(16,i+1))
    local replay = C.record(app,i,m.marks[1])
    assert(Story.card(app,i,replay).silver==result.card.silver)
  end
  assert(seen.voss and seen.calloway and seen.sandoval and seen.hartigan and seen.reyes)
  app:save(); app:load_save(); app:go_campaign()
  press("back")
  for i=16,1,-1 do
    local card = app.scene.card
    assert(app.scene.index==i and card.silver==card.total)
    love.draw()
    press("dpleft")
  end
  assert(app.scene.index==16)
  app.storage_error,app.storage_notice=true,"Profile not saved. Check the SD card."
  capture("road_storage")
  app.storage_error,app.storage_notice=nil,nil
  app.settings.swap_ab=true; app:apply_settings()
  press("a"); assert(not app.scene.map)
  love.keypressed("tab"); step(); love.keyreleased("tab"); step()
  assert(app.scene.map)
  press("b"); assert(app.scene.campaign.index==16)
  assert(U.serialize(app.career.season)==season)
  print("Road navigation, rival invitations, medals and save checks passed")
end
