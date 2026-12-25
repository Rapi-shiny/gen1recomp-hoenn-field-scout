local FieldEffects = require("src.core.game3.field_effects")
local ModRuntime = require("src.mods.Runtime")

local Marker = {}
local tileSize = 16
local frames = {
  {
    "............",
    "...++++++...",
    "..+##*###+..",
    ".+########+.",
    ".+########+.",
    "..+######+..",
    "...++++++...",
    "............",
  },
  {
    "............",
    "....++++....",
    "..++##*#++..",
    ".+########+.",
    "+##########+",
    ".++######++.",
    "...++++++...",
    "............",
  },
}
local palette = {
  ["+"] = { 0.13, 0.28, 0.21, 0.78 },
  ["#"] = { 0.04, 0.08, 0.07, 0.87 },
  ["*"] = { 0.40, 0.58, 0.41, 0.84 },
}
local images = {}

local function frameImage(index)
  if images[index] then return images[index] end
  local rows = frames[index]
  local pixels = love.image.newImageData(#rows[1], #rows)
  for y, row in ipairs(rows) do
    for x = 1, #row do
      local color = palette[row:sub(x, x)]
      if color then pixels:setPixel(x - 1, y - 1, unpack(color)) end
    end
  end
  local sprite = love.graphics.newImage(pixels)
  sprite:setFilter("nearest", "nearest")
  images[index] = sprite
  return sprite
end

function Marker.draw(x, y, camX, camY)
  local phase = 1 + math.floor(love.timer.getTime() * 4) % #frames
  local sprite = frameImage(phase)
  local g = love.graphics
  g.push("all")
  g.setColor(1, 1, 1, 1)
  g.draw(sprite, x * tileSize - camX + 2, y * tileSize - camY + 5)
  g.pop()
end

local projectedMesh
-- SuperVoxel69 projects map coordinates through its own camera. Keep the
-- marker on the ground by projecting the four corners of its sprite.
function Marker.drawProjected(x, y, project)
  local left, top = x * tileSize + 2, y * tileSize + 5
  local x0, y0 = project(left, top)
  local x1, y1 = project(left + 12, top)
  local x2, y2 = project(left + 12, top + 8)
  local x3, y3 = project(left, top + 8)
  if not (x0 and x1 and x2 and x3) then return end
  local g = love.graphics
  local vertices = {
    { x0, y0, 0, 0, 1, 1, 1, 1 }, { x1, y1, 1, 0, 1, 1, 1, 1 },
    { x2, y2, 1, 1, 1, 1, 1, 1 }, { x3, y3, 0, 1, 1, 1, 1, 1 },
  }
  if not projectedMesh then
    projectedMesh = g.newMesh(vertices, "fan", "stream")
  else
    projectedMesh:setVertices(vertices)
  end
  local phase = 1 + math.floor(love.timer.getTime() * 4) % #frames
  projectedMesh:setTexture(frameImage(phase))
  g.push("all")
  g.origin()
  g.setShader()
  g.setBlendMode("alpha")
  g.setColor(1, 1, 1, 1)
  g.draw(projectedMesh)
  g.pop()
end

function Marker.register(drawLayer)
  local layers = FieldEffects._hoennFieldScoutLayers
  if not layers then
    -- Render between the map and its actors, using the native field camera.
    -- The current event bus selects the callback for the loaded mod session.
    layers = setmetatable({}, { __mode = "kv" })
    FieldEffects._hoennFieldScoutLayers = layers
    local drawBehind = FieldEffects.drawBehind
    function FieldEffects.drawBehind(camX, camY, ...)
      drawBehind(camX, camY, ...)
      local draw = layers[ModRuntime.events]
      if draw then draw(camX or 0, camY or 0) end
    end
  end
  layers[ModRuntime.events] = drawLayer
end

return Marker
