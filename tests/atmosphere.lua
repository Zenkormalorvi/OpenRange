-- Cover every weather preset and verify that animation is independent
-- of simulation steps, hidden on Low and clear of the objective.
-- Rain, dust and snow always fall. Clear skies (day, dawn, sunset) carry
-- a few sunlit motes when there is a breeze. Fog and overcast stay still.
return function()
  local G, A = love.graphics, require("src.atmosphere")
  local W, D = require("src.world"), require("src.data")
  local line, circle, draw = G.line, G.circle, G.draw
  local samples, sky
  local target = {_sx=401, _sy=255, _sw=36, _sh=46}
  local function observe(x,y)
    local d=(x-320)^2+(y-244)^2
    assert(d>32^2 and d<208^2)
    assert(math.abs(x-target._sx)>=27 or math.abs(y-target._sy)>=32, "weather obscured target")
    samples[#samples+1]=string.format("%.3f,%.3f",x,y)
  end
  G.line=function(x,y) observe(x,y) end
  G.circle=function(_,x,y) observe(x,y) end
  G.draw=function(_,quad,x,y)
    sky[#sky+1]=string.format("%.3f,%.3f",x,y)
  end
  local function render(world,t,low)
    local cam={yaw=0,pitch=0,ppr=6000,low=low}
    A.begin(world,cam,t)
    samples,sky={},{}
    A.sky(world,cam,320,244,216,0)
    A.particles(world,cam,320,244,216)
    assert(#sky>0)
    return table.concat(samples,"/"),table.concat(sky,"/"),cam
  end
  local seen, motes={}, 0
  for _,v in ipairs(D.venues) do
    for _,seed in ipairs({1,3,4,8,11,7567}) do
      local world, reference = W.new(v,seed), W.new(v,seed)
      world.targets={target}
      local mode=A.condition(world)
      seen[mode]=true
      local particles,sky,cam=render(world,0,false)
      local moved,clouds=render(world,1,false)
      assert(sky~=clouds,"clouds should drift")
      local clear=mode=="day" or mode=="dawn" or mode=="sunset"
      if mode=="snow" or mode=="rain" or mode=="dust" or (clear and cam.breeze>0.14) then
        assert(#particles>0 and particles~=moved, mode.." should animate")
        if clear then motes=motes+1 end
      else assert(#particles==0, mode.." should have no particles") end
      assert(render(world,0,false)==particles,"non-deterministic animation")
      local _,low_sky=render(world,0,true)
      local quiet,still=render(world,1,true)
      assert(quiet=="" and still==low_sky, "low detail should skip animation")
      assert(world.time==0 and world.rng.next()==reference.rng.next(), "weather changed gameplay")
    end
  end
  for _,kind in ipairs({"rain","dust","snow","fog","day","dawn","sunset","overcast"}) do
    assert(seen[kind],kind)
  end
  assert(motes>0,"no breezy clear sky showed motes")
  G.line,G.circle,G.draw=line,circle,draw
  print("Eight weather presets, clear-sky motes, deterministic animation, clearance and Low detail passed")
end
