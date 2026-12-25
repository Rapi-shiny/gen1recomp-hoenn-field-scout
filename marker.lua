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
local palettes = {
  grass = {
    ["+"] = { 0.13, 0.28, 0.21, 0.78 },
    ["#"] = { 0.04, 0.08, 0.07, 0.87 },
    ["*"] = { 0.40, 0.58, 0.41, 0.84 },
  },
  cave = {
    ["+"] = { 0.50, 0.43, 0.35, 0.90 },
    ["#"] = { 0.12, 0.10, 0.11, 0.92 },
    ["*"] = { 0.80, 0.72, 0.56, 0.90 },
  },
}
local images = { grass = {}, cave = {} }

local function frameImage(index, variant)
  local cache = images[variant]
  if cache[index] then return cache[index] end
  local palette = palettes[variant]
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
  cache[index] = sprite
  return sprite
end

function Marker.draw(x, y, camX, camY, variant)
  local phase = 1 + math.floor(love.timer.getTime() * 4) % #frames
  local sprite = frameImage(phase, variant or "grass")
  local g = love.graphics
  g.push("all")
  g.setColor(1, 1, 1, 1)
  g.draw(sprite, x * tileSize - camX + 2, y * tileSize - camY + 5)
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
