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

-- Draw projected pixel rows on the HUD after the voxel world is presented.
-- The projector returns coordinates in the voxel canvas, which can differ
-- from the window size and render resolution.
function Marker.drawProjected(x, y, voxel, viewport, mirrored, groundY, groundShift, grass)
  local w, h = voxel.size()
  if not (w and h and w > 0 and h > 0 and viewport and viewport.gameWidth > 0
      and viewport.gameHeight > 0) then return end
  -- The original 12x8 mark is small against voxel grass. Center a wider
  -- footprint in the tile there, keeping its depth on the ground plane.
  local width, depth = grass and 15 or 12, grass and 12 or 8
  local left = x * tileSize + (tileSize - width) / 2
  local top = y * tileSize + (grass and (tileSize - depth) / 2 or 5)
  local function point(px, py)
    local sx, sy = voxel.project(left + (px - left) * width / 12,
      groundY or 0, top + (py - top) * depth / 8 + (groundShift or 0))
    if not (sx and sy) then return nil end
    if mirrored then sy = h - sy end
    return viewport.gameX + sx / w * viewport.gameWidth,
      viewport.gameY + sy / h * viewport.gameHeight
  end
  local polygons = {}
  local phase = 1 + math.floor(love.timer.getTime() * 4) % #frames
  for row, pixels in ipairs(frames[phase]) do
    local col = 1
    while col <= #pixels do
      local symbol = pixels:sub(col, col)
      local stop = col + 1
      while stop <= #pixels and pixels:sub(stop, stop) == symbol do stop = stop + 1 end
      if palette[symbol] then
        local x0, y0 = point(left + col - 1, top + row - 1)
        local x1, y1 = point(left + stop - 1, top + row - 1)
        local x2, y2 = point(left + stop - 1, top + row)
        local x3, y3 = point(left + col - 1, top + row)
        if x0 and x1 and x2 and x3 then
          polygons[#polygons + 1] = { palette[symbol], { x0, y0, x1, y1, x2, y2, x3, y3 } }
        end
      end
      col = stop
    end
  end
  if #polygons == 0 then return end
  local g = love.graphics
  g.push("all")
  g.origin()
  g.setShader()
  g.setBlendMode("alpha")
  g.setScissor(viewport.gameX, viewport.gameY, viewport.gameWidth, viewport.gameHeight)
  for _, poly in ipairs(polygons) do
    g.setColor(poly[1])
    g.polygon("fill", poly[2])
  end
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
