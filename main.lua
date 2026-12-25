local ID = "hoenn_field_scout"

return function(mod)
  local function localModule(path)
    local source = assert(mod:read(path), "Missing " .. path)
    return assert(load(source, "@" .. ID .. "/" .. path))()
  end

  local Survey = localModule("survey.lua")
  local Route = localModule("route.lua")
  local View = localModule("view.lua")
  local Marker = localModule("marker.lua")
  local Battle = require("src.core.game3.battle")
  local Catching = require("src.core.game3.battle.catching")
  local Collision = require("src.core.game3.collision")
  local Dex = require("src.core.game3.dex")
  local Encounters = require("src.core.game3.encounters")
  local Field = require("src.core.game3.field")
  local Forced = require("src.core.game3.forced_movement")
  local Player = require("src.core.game3.player")
  local Pokemon = require("src.core.game3.pokemon")
  local Runtime = require("src.core.game3.runtime")
  local Safari = require("src.core.game3.safari")
  local Stack = require("src.ui.game3.stack")
  local StartMenu = require("src.ui.game3.start_menu")
  local Options = require("src.core.game3.options")
  local Chrome = require("src.ui.game3.chrome")
  local GameFont = require("src.ui.game3.frlg_font")
  local Pipelines = require("src.render.Pipelines")
  local Renderer = require("src.render.Renderer")
  View.setFont(GameFont)

  local game, session
  local function frameType()
    local options = (game and game.options) or (game and game.save and game.save.options) or {}
    local cart = Options.block(options)
    return tonumber(cart and cart.frameType) or 0
  end
  local trace, pending, trackedBattle, notice
  local chainSpecies, chain, quietSteps = nil, 0, 0
  local fastStep = false

  local function clearChain()
    chainSpecies, chain = nil, 0
  end

  local function clearField()
    trace, pending, notice = nil, nil, nil
    quietSteps, fastStep = 0, false
    clearChain()
  end

  local function syncSession()
    local current = game and game.phase == "field" and game.session or nil
    if current ~= session then
      clearField()
      trackedBattle, session = nil, current
    end
    return current
  end

  local function showNotice(message)
    notice = { message = message, seconds = 3 }
  end

  local function loseTrace(message)
    trace, fastStep = nil, false
    clearChain()
    showNotice(message)
  end

  local function rankOf(species)
    local ranks = mod.save:get("ranks")
    local count = type(ranks) == "table" and tonumber(ranks[tostring(species)]) or nil
    return count and math.max(0, math.min(999, math.floor(count))) or 0
  end

  local function record(species)
    local ranks = mod.save:get("ranks")
    if type(ranks) ~= "table" then ranks = {} end
    ranks[tostring(species)] = math.min(999, rankOf(species) + 1)
    mod.save:set("ranks", ranks)
  end

  local function catalog(current)
    return Survey.catalog(Encounters.tableFor(current.map), Pokemon, {
      isSeen = function(species) return current.dex and Dex.isSeen(current.dex, species) end,
      isCaught = function(species) return current.dex and Dex.isCaught(current.dex, species) end,
    }, rankOf)
  end

  local function canSearch(current)
    if not current or not current.map or not Runtime.isActive() or Battle.isActive()
        or Field.locked or Safari.isActive(current) or Player.underwater then return false end
    local map = tostring(current.map):upper():gsub("[^A-Z0-9]", "")
    return not (map:find("SAFARIZONE", 1, true) or map:find("BATTLEFRONTIER", 1, true)
      or map:find("BATTLEPYRAMID", 1, true))
  end

  local function terrain()
    return Player.surfing and "water" or "land"
  end

  local function access(mode)
    local surfing = mode == "water"
    return function(x, y, nx, ny, direction)
      if not Collision.inBounds(nx, ny) or Collision.warpAt(nx, ny)
          or (Collision.isWater(nx, ny) == true) ~= surfing then return false end
      local behavior = Collision.behavior(nx, ny)
      if behavior == nil or Collision.isWarpMetatileBehavior(behavior)
          or Forced.isForcedMovementTile(behavior) then return false end
      local elevation = Collision.elevationAt(x, y)
      if not elevation or elevation == 0 then elevation = Player.currentElevation end
      return Collision.canEnter(game, nx, ny, {
        fromX = x, fromY = y, dir = direction, elevation = elevation, surfing = surfing,
      })
    end
  end

  local function rollPersonality(current, encounter, rank)
    local playerId = tonumber(current.trainerId or current.id or current.playerId)
    local tries = 1 + math.min(4, math.floor(rank / 15)) + math.min(4, math.floor(chain / 5))
    local secret = playerId and Catching.playerSecretId(current)
    local personality
    for _ = 1, tries do
      personality = math.random(0, 65535) * 65536 + math.random(0, 65535)
      if not playerId or Pokemon.isShiny({
        personality = personality, otId = playerId, otSecretId = secret,
        species = encounter.speciesId, level = encounter.level, ivs = encounter.ivs,
      }) then break end
    end
    return personality
  end

  local function startTrace(current, row, automatic)
    if not canSearch(current) then return false, "Cannot search here." end
    if Player.biking then return false, "Get off the bike first." end
    local mode = terrain()
    local spans = Survey.spans(row, mode)
    if not spans then
      if row.habitats.water or row.habitats.fishing then return false, "Use Surf to track it." end
      if row.habitats.land then return false, "Get onto land first." end
      return false, "This habitat can only be logged."
    end
    local path = Route.find(Player.cellX, Player.cellY, access(mode), function(x, y, distance)
      return distance >= 3 and Encounters.terrainAt(x, y) == mode
    end, 8, math.random)
    if not path then return false, "No signal nearby. Try another spot." end
    if chainSpecies ~= row.species then clearChain() end
    local encounter, potential, move = Survey.specimen(row, spans, chain, Pokemon, math.random)
    encounter.personality = rollPersonality(current, encounter, row.rank)
    local ability = Pokemon.abilityId(row.species, encounter.personality)
    trace = {
      map = current.map, mode = mode, species = row.species, path = path,
      x = path[1].x, y = path[1].y, steps = 24, encounter = encounter,
      potential = potential, move = move, ability = ability, rank = row.rank,
      anonymous = automatic and not row.known,
    }
    notice, fastStep, quietSteps = nil, false, 0
    return true
  end

  local function closeScreen()
    Stack.pop(ID)
  end

  local function openScreen(activeGame, activeSession)
    game = activeGame or game or Runtime._game
    local current = syncSession()
    if not current or (activeSession and current ~= activeSession) then return end
    mod.save:set("unlocked", true)
    local rows = catalog(current)
    StartMenu.close(true)
    local screen = View.menu(rows, function(species)
      return species == chainSpecies and chain or 0
    end, function(row)
      if not row then return false, "No wild species logged here." end
      if not row.known then return false, "See this Pokemon before tracking it." end
      local ok, message = startTrace(syncSession(), row, false)
      if ok then closeScreen() end
      return ok, message
    end, function()
      if trace then loseTrace("Search cancelled.") end
      closeScreen()
    end, closeScreen, frameType, Chrome.userFrame, Chrome.windowFillColor, function(species)
      return Pokemon.frontPic(species, 0, false)
    end)
    Stack.push(ID, screen, { hideBelow = true, fullscreen = true })
  end

  mod.hooks:wrap("ui.start_menu.items", function(next, activeGame, items)
    local original = next(activeGame, items)
    if type(original) ~= "table" then return original end
    local hasDex, exit, regular = false, nil, false
    for i, item in ipairs(original) do
      if item.id == ID then return original end
      if item.id == "pokedex" then hasDex = true end
      if item.id == "mods" then regular = true end
      if item.id == "exit" then exit = i end
    end
    if not (hasDex and regular and exit) then return original end
    local rows = {}
    for i, item in ipairs(original) do rows[i] = item end
    table.insert(rows, exit, { id = ID, label = "NAVI-DEX", onSelect = openScreen })
    return rows
  end)

  local function markerVisible()
    if not (trace and trace.mode == "land" and session and game and game.phase == "field"
        and game.session == session and session.map == trace.map and Runtime.isActive()) then return false end
    if Stack.busy() or Field.locked or Battle.isActive() then return false end
    return Encounters.terrainAt(trace.x, trace.y) == "land"
  end

  local function drawLandMarker(camX, camY)
    if markerVisible() then Marker.draw(trace.x, trace.y, camX, camY) end
  end

  local voxelLibrary, voxel, voxelScene
  local function drawVoxelMarker(viewport)
    if not markerVisible() or Pipelines.worldPipeline() ~= "supervoxel69" then return end
    if type(mod.find) ~= "function" then return end
    local ok, sv = pcall(mod.find, "supervoxel69")
    local lib = ok and sv and sv.exports and sv.exports.lib
    if not (lib and lib.generation == 3 and type(lib.require) == "function") then return end
    if lib ~= voxelLibrary then
      local loaded, result = pcall(lib.require, "Voxel3D")
      if not loaded then return end
      voxelLibrary, voxel, voxelScene = lib, result, nil
      if type(lib.gen3) == "function" then
        local sceneOk, scene = pcall(lib.gen3, "Scene")
        if sceneOk then voxelScene = scene end
      end
    end
    if not (voxel and voxel.project and voxel.size) then return end
    local mirrored = Renderer.mirrorsWorldOverride and Renderer.mirrorsWorldOverride() or false
    local groundY, groundShift = 0, 0
    if voxelScene and voxelScene.placeAt then
      groundY, groundShift = voxelScene.placeAt(trace.x * 16 + 8, trace.y * 16 + 8)
    end
    -- SuperVoxel69's world override fills the renderer's world rectangle.
    -- The HUD viewport is a separately fitted UI rectangle and can have
    -- different margins. Using it makes the marker drift as the camera moves.
    local rect = Renderer:frameRects()
    if not rect then return end
    Marker.drawProjected(trace.x, trace.y, voxel, {
      gameX = rect.vux, gameY = rect.vuy,
      gameWidth = rect.vuw, gameHeight = rect.vuh,
    }, mirrored, groundY, groundShift)
  end

  mod.events:on("game.ready", function(event)
    game = event.game
    Marker.register(drawLandMarker)
  end)

  mod.events:on("map.entered", function(event)
    if event.mapId ~= event.fromMapId then clearField() end
  end)
  mod.events:on("map.reloaded", clearField)

  mod.hooks:wrap("input.step", function(next, activeGame, dt)
    if activeGame == game then
      syncSession()
      if notice then
        notice.seconds = notice.seconds - (dt or 1 / 60)
        if notice.seconds <= 0 then notice = nil end
      end
    end
    return next(activeGame, dt)
  end)

  mod.hooks:wrap("movement.speed", function(next, frames, context)
    if trace and context and context.player == Player then
      fastStep = context.running or context.onBike or Player.jumping
    end
    return next(frames, context)
  end)

  mod.events:on("world.stepped", function(event)
    local current = syncSession()
    if not current or event.mapId ~= current.map then return end
    if pending then
      pending = nil
      clearChain()
    end
    if trace then
      if current.map ~= trace.map or terrain() ~= trace.mode or Player.underwater then
        return loseTrace("The signal was lost.")
      end
      local distance = math.abs(event.x - trace.x) + math.abs(event.y - trace.y)
      if Player.biking or (fastStep and distance <= 3) then
        return loseTrace("It fled. Approach at a walk.")
      end
      fastStep = false
      trace.steps = trace.steps - 1
      if distance == 0 then return end -- The encounter hook runs after this event.
      if trace.steps <= 0 then return loseTrace("The signal faded.") end
      local nextStep = trace.path[#trace.path]
      if nextStep and nextStep.x == event.x and nextStep.y == event.y then
        trace.path[#trace.path] = nil
      else
        trace.path = Route.find(event.x, event.y, access(trace.mode), function(x, y)
          return x == trace.x and y == trace.y
        end, math.min(12, trace.steps))
        if not trace.path then return loseTrace("Too far from the signal.") end
      end
      return
    end

    if not mod.save:get("unlocked") or not canSearch(current) or Stack.busy()
        or Player.biking or Encounters.terrainAt(event.x, event.y) ~= terrain() then return end
    quietSteps = quietSteps + 1
    if quietSteps < 24 then return end
    quietSteps = 0
    if math.random(1, 3) ~= 1 then return end
    local rows = catalog(current)
    local candidates = {}
    for _, row in ipairs(rows) do
      if Survey.spans(row, terrain()) then candidates[#candidates + 1] = row end
    end
    if #candidates > 0 then startTrace(current, candidates[math.random(1, #candidates)], true) end
  end)

  mod.hooks:wrap("encounter.roll", function(next, pool, context)
    local options = context and context.opts
    if trace and options and trace.map == context.mapId and trace.mode == context.terrain
        and trace.x == options.x and trace.y == options.y and canSearch(session) then
      pending, trace = trace, nil
      local encounter = pending.encounter
      local rules = Encounters.rules()
      if rules.wildHeldItem then encounter.item = rules.wildHeldItem(encounter.speciesId) end
      return encounter
    end
    return next(pool, context)
  end)

  mod.events:on("battle.started", function(event)
    if not syncSession() then return end
    local species = tonumber(event.speciesId)
    if event.kind == "wild" and species and species > 0 and mod.save:get("unlocked") then
      record(species)
    end
    if pending and event.kind == "wild" and species == pending.species
        and tonumber(event.level) == pending.encounter.level then
      trackedBattle = species
    else
      trackedBattle = nil
      clearChain()
    end
    trace, pending, notice, fastStep = nil, nil, nil, false
  end)

  mod.events:on("battle.ended", function(event)
    if not trackedBattle then return end
    if event.result == "win" or event.result == "catch" then
      chainSpecies, chain = trackedBattle, math.min(99, chain + 1)
      showNotice("Chain: " .. chain)
    else
      clearChain()
    end
    trackedBattle = nil
  end)

  mod.hooks:wrap("render.hud", function(next, activeGame, viewport)
    local result = next(activeGame, viewport)
    if not game or activeGame ~= game or game.phase ~= "field" or Battle.isActive() then return result end

    local top = Stack.top()
    if top and top.id == ID then
      top.mod.drawOverlay(viewport)
    elseif not top and (trace or notice) then
      drawVoxelMarker(viewport)
      View.hud(viewport, trace, notice, Pokemon, chain, frameType, Chrome.userFrame, Chrome.windowFillColor)
    end
    return result
  end)
end
