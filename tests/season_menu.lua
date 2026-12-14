-- Exercise the tabs with the real menu and saved-result format.
return function(app, capture, step, press)
  local Season = require("src.season")
  local I = require("src.input")
  local U = require("src.util")

  local function page(name)
    local G = love.graphics
    local p, pf = G.print, G.printf
    local lines = {}
    local function record(text)
      lines[#lines + 1] = tostring(text)
      assert(G.getFont().size >= 13, "Season text is too small")
    end
    G.print, G.printf = record, record
    love.draw()
    G.print, G.printf = p, pf
    capture("season_" .. name)
    return table.concat(lines, "\n")
  end

  app:go_season()
  assert(page("preview"):find(Season.EVENTS[6].name, 1, true))
  press("dpleft")
  local notes = page("rivals")
  for _, r in ipairs(Season.RIVALS) do assert(notes:find(r.note, 1, true)) end
  press("a")
  assert(app.scene.screen == "rifle" and app.scene.opts.mode == "season")
  press("b")
  app:new_season("308")
  app:go_season()
  local s = app.career.season
  press("dpright")
  assert(page("empty"):find("No results yet", 1, true))
  press("dpright")
  assert(app.scene.season_tab == 1, "no results page before the opening event")

  Season.add(s, 1, 48, { 36, 50, 33, 27, 28 })
  Season.add(s, 2, 42, { 40, 38, 34, 30, 26 })
  Season.add(s, 3, 13, { 16, 13, 12, 10, 8 })
  local before = U.serialize(app.career)
  assert(page("schedule"):find("NEXT", 1, true))
  press("dpright")
  local standings = page("standings")
  local rival, progress = Season.rival_story(s, Season.standings(s))
  assert(standings:find(rival, 1, true) and standings:find(progress, 1, true))
  press("x")
  assert(app.scene.drop_confirm)
  press("dpright")
  assert(not app.scene.drop_confirm, "turning a page must cancel abandon")
  local last = page("last")
  local _, ties = last:gsub("2nd", "")
  assert(last:find("13 hits") and ties == 2 and last:find("4th"), "tied places and PRS units")
  assert(U.serialize(app.career) == before, "browsing changed the career")
  press("a")
  assert(app.scene.event == 4, "confirm starts the next event even from the last result")
  press("b")
  assert(#s.results == 3 and app.scene.screen == "season")

  for i = 4, 6 do Season.add(s, i, 15, { 14, 13, 12, 11, 10 }) end
  app.career.titles = 1
  assert(page("complete"):find("champion", 1, true))
  press("dpright")
  assert(page("final"):find("FINAL STANDINGS", 1, true))
  press("a")
  assert(app.scene.screen == "rifle" and not app.scene.opts.change)

  app:new_season("removed")
  app:go_season()
  assert(page("missing"):find("unavailable", 1, true))
  press("a")
  assert(app.scene.opts.change, "missing entry still leads to replacement")
  press("b")
  I.keypressed("right"); step(1); I.keyreleased("right")
  assert(app.scene.season_tab == 2)
  press("x")
  page("abandon")
  press("x")
  assert(not app.career.season and app.scene.season_tab == 1)
  app.settings.swap_ab = true
  app:apply_settings()
  press("a")
  assert(app.scene.screen == "title", "swapped Back must return to title")
  print("season menu checks passed")
end
