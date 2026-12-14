-- src/fonts.lua: the fonts, made once LÖVE's graphics are up.
local F = {}
function F.load()
  local G = love.graphics
  F.tiny = G.newFont(9)
  F.small = G.newFont(11)
  F.medium = G.newFont(13)
  F.menu = G.newFont(16)
  F.big = G.newFont(20)
  F.title = G.newFont(26)
  F.banner = G.newFont(36)
  F.huge = G.newFont(44)
end
return F
