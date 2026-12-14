-- Exercise the marker in screen space and in the live Campaign HUD.
return function(app, capture, step, press)
  local M, G = require("src.campaign_marker"), love.graphics
  local line, printText, font = G.line, G.print, G.getFont()
  local strokes, labels
  G.line = function(...) strokes[#strokes+1] = {...} end
  G.print = function(...) labels[#labels+1] = {...} end
  local function draw(dx, dy, time)
    strokes, labels = {}, {}
    M.draw(320,244,216,320+dx,244+dy,10,12,12,time or 0)
    assert(#labels==1 and labels[1][1]=="T12" and G.getFont()==font)
    for _,s in ipairs(strokes) do
      for k=1,#s,2 do
        assert(s[k]>96 and s[k]<546 and s[k+1]>=32 and s[k+1]<431, "marker overlaps HUD")
      end
    end
  end
  draw(0,0)
  assert(#strokes==8 and labels[1][3]<244)
  draw(0,31)
  assert(labels[1][3]>275, "badge covers center")
  draw(33,176)
  draw(4,-185)
  assert(labels[1][3]>59)
  -- Include points inside the bounding square but outside the round view.
  for i=0,7 do
    local a=i*math.pi/4
    local x,y=260*math.cos(a),260*math.sin(a)
    for _,t in ipairs({0, math.pi/10}) do
      draw(x,y,t)
      assert(#strokes==4)
      local tip=strokes[4]
      local dx,dy=tip[3]-320,tip[4]-244
      assert(dx*x+dy*y>0 and math.abs(dx*y-dy*x)<0.001, "wrong direction")
      assert((tip[3]-tip[1])*x+(tip[4]-tip[2])*y>0, "reversed arrow")
    end
  end
  G.line, G.print = line, printText

  local original, seen = M.draw
  M.draw = function(cx,cy,r,x,y,w,h,n,t)
    assert(not seen, "duplicate marker")
    seen={n=n, dx=x-cx, dy=y-cy, r=r}
    original(cx,cy,r,x,y,w,h,n,t)
  end
  local function check(n)
    seen=nil
    love.draw()
    assert((seen and seen.n)==n, "expected marker "..tostring(n))
  end
  app.career.campaign={1}
  app:go_campaign(2)
  press("a")
  local r=app.scene
  check(2)
  assert(seen.dx>seen.r)
  app.settings.labels=false
  local prev=r.yaw
  r.yaw=r.yaw+seen.dx/require("src.scope").ppr(r.mag)
  check(2)
  assert(math.abs(seen.dx)<1)
  r.yaw=prev
  check(2)
  assert(seen.dx>seen.r, "stale marker with labels off")
  local target=r:called_target()
  target.hidden=true
  check(nil)
  target.hidden=false
  r.cam.b,r.cam.target=0.5,target
  check(nil)
  r.cam.b,r.cam.target=0,nil
  press("start")
  check(nil)
  press("start")
  r.drill.n=2
  check(3)
  local campaign=r.campaign
  r.campaign=nil
  check(nil)
  r.campaign=campaign
  r.drill.state="done"
  check(nil)
  M.draw=original
end
