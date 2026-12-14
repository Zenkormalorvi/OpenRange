-- The repeating material tiles are generated offline by tools/range_art.py.
-- Keep one per visited venue. No per-pixel Lua work on the handheld.
local T = { TILE = { prairie = 13, canyon = 28, desert = 16, alpine = 33 } }
local cache = {}

function T.get(venue)
  if cache[venue.id] == nil then
    local ok, tex = pcall(function()
      local image = love.graphics.newImage("src/art/ground-"..venue.id..".png", {mipmaps=true})
      image:setWrap("repeat","repeat")
      image:setFilter("linear","linear")
      if image.setMipmapFilter then image:setMipmapFilter("linear") end
      return image
    end)
    cache[venue.id] = ok and tex or false
  end
  return cache[venue.id] or nil
end

return T
