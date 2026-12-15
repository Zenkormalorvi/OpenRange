-- Postcards now follow ordinary records. Browsing a goal never launches
-- another mode or awards credit. Existing profiles keep their landscapes.
return function(app, screen, step, press)
  local Tour = require("src.tour")
  local U = require("src.util")
  local function has(text, wanted) assert(text:find(wanted, 1, true), wanted) end
  local function collection(confirm)
    press("dpup"); press("dpup"); press(confirm)
    press("dpup"); press("dpup"); press(confirm)
    assert(app.scene.screen=="postcards" and app.scene.page=="map")
  end
  local function pin()
    press("x")
    return app.settings.postcard
  end
  local function profile()
    return U.serialize({app.career, app.scores})
  end

  local title = screen("postcard_title")
  assert(not title:find("Tour"))
  press("y"); assert(app.scene.screen=="title" and app.scene.sel==1)
  collection("a")
  has(screen("empty_cards"), "0 / 12 stamps")
  assert(pin() ~= "prairie")
  local original = profile()
  press("a")
  has(screen("card_goals"), "Challenges  /  Skill Challenges")
  press("dpright")
  has(screen("locked_goal"), "40 more points")
  press("dpdown")
  has(screen("match_goal"), "Competition  /  Quick Match")
  press("dpright"); press("dpup")
  has(screen("course_goal"), "Competition  /  PRS")
  press("a"); press("y")
  assert(app.scene.page=="route" and profile()==original)
  press("b"); press("b")
  assert(app.scene.page=="Clubhouse" and app.scene.sel==4)
  press("b")

  -- Simulate a returning player with two badges and an incomplete postcard.
  app.career.badges.ch_walk, app.career.badges.ch_patience = true, true
  app:save(); app:load_save()
  assert(Tour.snapshot(app).count==2)
  local D = require("src.data")
  local ch = D.challenge_by_id("gongs")
  app:go_challenges(ch)
  press("a")
  local function earn()
    local r=app.scene
    assert(r.mode=="challenge" and r.challenge==ch)
    press("a")
    r.match.stage_points, r.match.stage_hits, r.match.stage_gongs=12,3,3
    r:end_stage("complete")
    press("a")
    assert(r.match.goal_ok)
  end
  earn()
  local points = app:points()
  assert(points==ch.reward and Tour.snapshot(app).collected==1)
  press("a"); earn()
  assert(app:points()==points, "replay paid twice")
  press("b"); press("b")
  collection("a")
  press("dpup"); assert(app.scene.card==1)
  has(screen("collected_card"), "X Set title")
  assert(pin()=="prairie")
  assert(pin()=="")

  -- All remaining goals can come from the pre-existing save keys alone.
  for _,card in ipairs(Tour.snapshot(app).cards) do
    for _,goal in ipairs(card.stops) do
      if goal.challenge then app.career.badges["ch_"..goal.challenge.id]=true
      else
        local prefix = goal.mode=="prs" and "prs:" or ""
        app.scores[prefix..card.venue.id..":legacy"] = goal.threshold
      end
    end
  end
  app:save(); app:load_save(); app:go_title()
  local saved = profile()
  collection("a")
  has(screen("all_cards"), "4 / 4 postcards")
  press("dpup"); assert(pin()=="desert")
  press("b"); press("b")
  has(screen("pinned_now"), '"src":[0,144,320,72]')
  app:load_save(); app:go_title()
  has(screen("pinned_after_restart"), '"src":[0,144,320,72]')
  app.settings.swap_ab=true; app:apply_settings()
  collection("b")
  press("b"); assert(app.scene.page=="route")
  press("a"); press("a"); press("a")
  assert(app.scene.screen=="title" and not app.scene.page and profile()==saved)
  print("Postcard collection checks passed")
end
