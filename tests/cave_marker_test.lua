-- Run from the repository root with Lua 5.3+ or LuaJIT.
-- Exercise the real mod, route finder and marker with a headless field/graphics stub.
unpack = unpack or table.unpack
local prefix = "src.core.game3."
local events, hooks, save = {}, {}, {}
local mod = {
  events = { on = function(_, name, fn) events[name] = fn end },
  hooks = { wrap = function(_, name, fn) hooks[name] = fn end },
  save = {
    get = function(_, key) return save[key] end,
    set = function(_, key, value) save[key] = value end,
  },
  read = function(_, path)
    local f = assert(io.open(path, "r"))
    local contents = f:read("*a")
    f:close()
    return contents
  end,
}
local function stub(name, value) package.loaded[prefix .. name] = value; return value end
local game = { phase = "field", session = { map = "test", dex = {} },
  data = { maps = { test = { mapType = 4, cave = 0 } } } }
local field = stub("field", { locked = false })
local player = stub("player", { cellX = 0, cellY = 0 })
local battleActive, grass, terrain = false, false, "land"
local stackTop, engineActive = nil, true
local effects = stub("field_effects", { drawBehind = function() end })
package.loaded["src.mods.Runtime"] = { events = mod.events }
stub("battle", { isActive = function() return battleActive end })
stub("battle.catching", {})
stub("dex", { isSeen = function() return true end, isCaught = function() return false end })
stub("collision", {
  inBounds = function(x, y) return y == 0 and x >= 0 and x <= 3 end,
  warpAt = function() return false end,
  isWater = function() return terrain == "water" end,
  isGrass = function() return grass end,
  behavior = function() return 0 end,
  elevationAt = function() return 0 end,
  isWarpMetatileBehavior = function() return false end,
  canEnter = function() return true end,
})
local slots = { slots = { { species = 1, level = 5 } } }
stub("encounters", {
  tableFor = function() return { land = slots, water = slots } end,
  terrainAt = function() return terrain end,
  rules = function() return {} end,
})
stub("forced_movement", { isForcedMovementTile = function() return false end })
stub("pokemon", {
  national = function(species) return species end,
  name = function() return "Test species" end,
  abilityId = function() return 1 end,
})
stub("runtime", { isActive = function() return engineActive end })
stub("safari", { isActive = function() return false end })
package.loaded["src.ui.game3.stack"] = {
  push = function(_, screen) stackTop = screen end,
  pop = function() stackTop = nil end,
  busy = function() return stackTop ~= nil end,
}
package.loaded["src.ui.game3.start_menu"] = { close = function() end }

local draws, created, time = {}, 0, 0
love = {
  timer = { getTime = function() return time end },
  image = { newImageData = function(w, h)
    assert(w == 12 and h == 8)
    local pixels = {}
    return { pixels = pixels, setPixel = function(_, x, y, ...)
      pixels[x .. ":" .. y] = { ... }
    end }
  end },
  graphics = {
    newImage = function(data)
      created = created + 1
      return { data = data, setFilter = function(_, min, mag)
        assert(min == "nearest" and mag == "nearest")
      end }
    end,
    push = function() end, pop = function() end, setColor = function() end,
    draw = function(image, x, y)
      draws[#draws + 1] = { image = image, x = x, y = y }
    end,
  },
}
assert(loadfile("main.lua"))()(mod)
events["game.ready"]({ game = game })
local function clear()
  events["map.reloaded"]()
end
local function start()
  local items = hooks["ui.start_menu.items"](function(_, rows) return rows end, game,
    { { id = "pokedex" }, { id = "mods" }, { id = "exit" } })
  items[3].onSelect(game, game.session)
  stackTop.handleInput({ wasPressed = function(_, button) return button == "a" end })
  assert(stackTop == nil, "A valid signal should start and close the menu")
end
local count = 0
local function render(expected)
  draws = {}
  effects.drawBehind(7, 9)
  assert(#draws == expected, "Expected " .. expected .. " marker(s), got " .. #draws)
  count = count + 1
  if expected == 1 then
    assert(draws[1].x == 43 and draws[1].y == -4, "Marker must follow the field camera")
    return draws[1].image
  end
end

-- MapType 4, even with cave=0 (no Flash required).
render(0)
start()
local cave = render(1)
assert(cave.data.pixels["3:1"][1] == 0.50, "Cave outline uses the stone palette")
render(1)
assert(created == 1, "The same cave frame is cached")
time = 0.25
assert(render(1) ~= cave, "The cave marker animates")
assert(created == 2, "Both cave frames have their own cache entry")
time = 0
assert(render(1) == cave, "The cave animation reuses the first frame")

-- Flash-required cave, including the numeric string form of the header.
game.data.maps.test = { mapType = "4", cave = 1 }
assert(render(1) == cave)

-- The unchanged green grass marker uses a distinct image cache.
clear()
game.data.maps.test = { mapType = 3 }
grass = true
start()
local green = render(1)
assert(green ~= cave)
assert(green.data.pixels["3:1"][1] == 0.13, "Grass palette must be unchanged")
assert(created == 3, "The first grass frame gets a separate cache entry")
grass = false
render(0)
game.data.maps.test = { mapType = 8, cave = 1 }
render(0) -- The Flash flag alone must not enable caves.
game.data.maps.test = nil
render(0) -- Missing map metadata fails safely.
game.data.maps.test = { mapType = 4 }
render(1)
terrain = nil
render(0) -- Cave tile no longer supports encounters.
terrain = "land"

-- Existing lifecycle/visibility rules must still apply.
field.locked = true
render(0)
field.locked = false
battleActive = true
render(0)
battleActive = false
stackTop = {}
render(0)
stackTop = nil
engineActive = false
render(0)
engineActive = true
game.session.map = "different"
render(0)
game.session.map = "test"

-- The marker disappears when the existing encounter hook consumes the trace.
local encounter = hooks["encounter.roll"](function() error("Signal was not consumed") end, {},
  { mapId = "test", terrain = "land", opts = { x = 3, y = 0 } })
assert(encounter.speciesId == 1)
render(0)
clear()

-- Automatic signals also use the land marker.
local random = math.random
math.random = function(lo) return lo end
for _ = 1, 24 do events["world.stepped"]({ mapId = "test", x = 0, y = 0 }) end
math.random = random
render(1)
events["map.entered"]({ fromMapId = "test", mapId = "different" })
render(0)

-- Surf signals remain radar-only, even on a cave map.
terrain = "water"
player.surfing = true
start()
render(0)
print("PASS: " .. count .. " marker visibility checks plus animation, caching and encounter assertions")
