-- Exercise the actual Clubhouse row, existing budget and profile writes.
return function(app, capture, step, press)
  local Campaign = require("src.campaign")
  local Season = require("src.season")
  local Room = require("src.clubroom")
  local Shop = require("src.shop")
  local U = require("src.util")
  local today = "20280229"
  function app:daily_key() return today end
  local function tap(...) for _,k in ipairs({...}) do press(k) end end
  local function open()
    app:go_title()
    tap("dpup","dpup","a","dpup","a")
    assert(app.scene.screen=="clubroom")
  end
  local function club() return app.career.clubroom end
  local function cash() return Shop.cash(app) end

  open()
  capture("empty_room")
  tap("dpright","a","a")
  assert(cash()==0 and not club().owned.rug)
  tap("dpright","a","a")
  assert(club().deals.quilt=="signed" and cash()==0)
  capture("signed_offer")
  press("b")
  assert(app.scene.page=="Clubhouse" and app.scene.sel==5)
  app.career.campaign={1}
  assert(app:save() and club().dates.first==today)
  today="20280301"
  app:load_save()
  open()
  assert(app.scene.photos==1 and club().dates.first=="20280229")
  tap("dpright","dpright","a")
  assert(cash()==60 and club().deals.quilt=="paid" and club().placed.quilt)
  capture("first_sponsor")
  tap("a","a","a")
  assert(cash()==60 and club().placed.quilt)
  app:load_save()
  open()
  tap("dpright","dpright","a")
  assert(cash()==60 and app.scene.tab==2)
  tap("dpup","dpup","dpup","dpup","a")
  assert(app.scene.confirm and cash()==60)
  capture("rug_confirm")
  tap("b")
  assert(not app.scene.confirm and not club().owned.rug)
  -- Leaving a failed transaction must not charge on the next valid save.
  local write=love.filesystem.write
  love.filesystem.write=function() return false end
  tap("a","a")
  assert(app.storage_error and cash()==60 and not club().owned.rug)
  love.filesystem.write=write
  app:save()
  app:load_save()
  assert(not club().owned.rug and cash()==60)
  tap("a","a")
  assert(club().owned.rug and cash()==20 and club().placed.rug)
  tap("a")
  assert(club().owned.rug and not club().placed.rug and cash()==20)
  tap("a")
  app.settings.career_locks=false
  tap("dpdown","a")
  assert(not club().owned.fern and cash()==20)
  app.settings.career_locks=true
  tap("a")
  assert(not club().owned.fern and cash()==20)
  tap("b")

  for i,m in ipairs(Campaign.missions) do app.career.campaign[i]=m.marks[3] end
  app.career.season=Season.new("308",2028,1)
  for i=1,#Season.EVENTS do Season.add(app.career.season,i,10,{1,2,3,4,5}) end
  app.career.arcade={cups=1}
  for _,id in ipairs({"gongs","walk","patience"}) do app.career.badges["ch_"..id]=true end
  app:save()
  app:load_save()
  open()
  assert(app.scene.awards==5 and app.scene.photos==10)
  assert(club().dates.first=="20280229" and club().dates.gold=="20280301")
  tap("dpright","dpright")
  assert(app.scene.index[3]==2)
  for i=2,4 do
    tap("a","a")
    if i<4 then press("dpdown") end
  end
  assert(cash()==20+100+180+240 and club().placed.cat and app:points()==0)
  tap("dpleft")
  for i=1,3 do tap("dpdown","a","a") end
  assert(cash()==180 and club().owned.lamp)
  tap("dpleft")
  capture("full_room")
  step(10)
  tap("dpleft")
  capture("gold_album")
  local saved=U.serialize(app.career)
  for tab=1,4 do
    for i=1,10 do press("dpdown");love.draw() end
    press("dpleft")
  end
  tap("b")
  app:load_save()
  assert(saved==U.serialize(app.career),"Browsing or reloading changed the room")
  app.career.clubroom={placed="bad",owned={fern=-1},deals={cat="fake"},dates={gold="20280399"}}
  Room.sync(app,true)
  assert(not club().owned.fern and not club().deals.cat and club().dates.gold=="legacy")
  app.career.clubroom=nil
  Room.sync(app,true)
  assert(club().dates.first=="legacy" and cash()==180)
  app.settings.swap_ab=true
  app:apply_settings()
  app:set_scene(Room.new(app))
  press("dpright")
  capture("legacy_room")
  press("b")
  assert(app.scene.confirm)
  press("a")
  assert(not app.scene.confirm and cash()==180)
  print("Trophies, album migration, verified decor purchases and sponsor payouts passed")
end
