-- Exercise the real renderer, including its terrain mesh and sprite batches.
return function(app)
  local D, W = require("src.data"), require("src.world")
  local Scope, Art = require("src.scope"), require("src.range_art")
  local G = love.graphics
  G.setFont(require("src.fonts").small)
  local origDraw, origPrint, origImage = G.draw, G.print, G.newImage
  local images, kinds, tags, faces, strips = {}, {}, {}, {}, 0
  G.newImage = function(path, ...)
    if type(path)=="string" then images[path]=(images[path] or 0)+1 end
    return origImage(path,...)
  end
  G.draw = function(obj, quad, ...)
    if obj.map then
      assert(obj.range[1]+obj.range[2]-1<=#obj.map, "terrain index overflow")
      strips=strips+1
    end
    origDraw(obj,quad,...)
  end
  G.print = function(s,x,y,...)
    if tostring(s):match("^T%d+$") then
      tags[#tags+1]={x=x,y=y,w=G.getFont():getWidth(s),h=G.getFont():getHeight()}
    end
    origPrint(s,x,y,...)
  end
  local face=Art.face
  Art.face = function(t,x,y,w,h)
    assert(w>0 and h>0)
    faces[t]={x=x,y=y,w=w,h=h}
    kinds[t.kind]=true
    face(t,x,y,w,h)
  end
  local frames=0
  for _,venue in ipairs(D.venues) do
    local world=W.new(venue,7567)
    for _,detail in ipairs({"high","low"}) do
      app.settings.detail=detail
      app.settings.labels=true
      for _,tg in ipairs(world.targets) do
        for _,mag in ipairs({5,25}) do
          tags,faces,strips={},{},0
          local yaw=(math.atan2 or math.atan)(tg.z,tg.x)
          local pitch=(math.atan2 or math.atan)(tg.y,math.sqrt(tg.x*tg.x+tg.z*tg.z))
          Scope.draw(world,{yaw=yaw,pitch=pitch,mag=mag,settings=app.settings,
            reticle="duplex",time=0,flights={},dust={}})
          assert(strips>0, "mesh silently fell back to flat bands")
          local f=assert(faces[tg], "missing target art")
          assert(math.abs(f.x-Scope.cx)<.001 and math.abs(f.y-Scope.cy)<.001)
          for _,tag in ipairs(tags) do
            for _,other in pairs(faces) do
              assert(math.abs(other.x-tag.x-tag.w/2)>=(other.w+tag.w)/2+2 or
                     math.abs(other.y-tag.y-tag.h/2)>=(other.h+tag.h)/2, "tag covers a face")
            end
          end
          local sprites={}
          Art.collect(world,{ppr=Scope.ppr(mag),yaw=yaw,pitch=pitch,low=detail=="low"},Scope.r,sprites)
          for _,s in ipairs(sprites) do
            local dx,dy=(s.az-yaw)*Scope.ppr(mag),(pitch-s.el)*Scope.ppr(mag)
            local size=s.size*Scope.ppr(mag)
            assert(math.abs(dx)>=(size+f.w)/2 or dy-size*.86>=f.h/2 or
                   dy+size*.14<=-f.h/2, "decorations cover "..venue.id.." T"..tg.n)
          end
          frames=frames+1
        end
      end
    end
    assert(images["src/art/"..venue.id..".png"]==1, "reload during pan")
  end
  for _,kind in ipairs({"ipsc","walker","plate","gong","popper","bull"}) do assert(kinds[kind],kind) end
  assert(images["src/art/faces.png"]==1 and images["src/art/flora.png"]==1)
  Art.face,G.draw,G.print,G.newImage=face,origDraw,origPrint,origImage
  print(frames.." views checked at both detail levels")
end
