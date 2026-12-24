local Survey = {}

local habitats = {
  { key = "land", label = "Land", fallback = "grass" },
  { key = "water", label = "Surf" },
  { key = "fishing", label = "Fish" },
  { key = "rocks", label = "Rocks", fallback = "rockSmash" },
}

local function level(value, fallback)
  return math.max(1, math.min(100, math.floor(tonumber(value) or fallback)))
end

function Survey.catalog(pool, pokemon, dex, rankOf)
  local rows, bySpecies = {}, {}
  pool = type(pool) == "table" and pool or {}
  for _, habitat in ipairs(habitats) do
    local area = pool[habitat.key] or (habitat.fallback and pool[habitat.fallback])
    local slots = type(area) == "table" and (area.slots or area.mons or area) or {}
    if type(slots) ~= "table" then slots = {} end
    for _, slot in ipairs(slots) do
      local value = type(slot) == "table" and (slot.species or slot[1]) or nil
      local species = tonumber(value) or (type(value) == "string" and pokemon.speciesFromName(value))
      if species and species > 0 and pokemon.national(species) then
        local row = bySpecies[species]
        if not row then
          row = { species = species, rank = rankOf(species), habitats = {}, labels = {} }
          row.caught = dex.isCaught(species)
          row.known = row.caught or row.rank > 0 or dex.isSeen(species)
          row.name = row.known and pokemon.name(species) or "Undiscovered"
          bySpecies[species], rows[#rows + 1] = row, row
        end
        local spans = row.habitats[habitat.key]
        if not spans then
          spans = {}
          row.habitats[habitat.key] = spans
          row.labels[#row.labels + 1] = habitat.label
        end
        local lo = level(slot.minLevel or slot.level or slot[2], 5)
        local hi = level(slot.maxLevel or slot.level or slot[2], lo)
        spans[#spans + 1] = { math.min(lo, hi), math.max(lo, hi) }
      end
    end
  end
  table.sort(rows, function(a, b)
    if a.known ~= b.known then return a.known end
    if a.name ~= b.name then return a.name < b.name end
    return a.species < b.species
  end)
  return rows
end

function Survey.spans(row, terrain)
  if terrain == "water" then return row.habitats.water or row.habitats.fishing end
  return row.habitats.land
end

local ivKeys = { "hp", "atk", "def", "spa", "spd", "spe" }

function Survey.specimen(row, spans, chain, pokemon, random)
  local span = spans[random(1, #spans)]
  local rank = row.rank
  local bonus = math.min(5, math.floor(chain / 3))
  if random(1, 100) <= math.min(25, rank) then bonus = bonus + 2 end
  local wildLevel = math.min(100, random(span[1], span[2]) + bonus)
  local quality = random(1, 100) + math.min(50, rank) + math.min(20, chain * 2)
  local potential = quality >= 140 and 3 or quality >= 116 and 2 or quality >= 90 and 1 or 0
  local ivs, slots = {}, {}
  for index, key in ipairs(ivKeys) do
    ivs[key] = random(0, 30)
    slots[index] = key
  end
  for _ = 1, potential do
    ivs[table.remove(slots, random(1, #slots))] = 31
  end

  local specialMove, moves
  if pokemon.eggMoves and random(1, 100) <= math.min(65, 12 + rank * 2 + chain) then
    local ok, eggs = pcall(pokemon.eggMoves, row.species)
    if ok and type(eggs) == "table" then
      local baseMoves = pokemon.movesAtLevel(row.species, wildLevel) or {}
      local nativeMoves, candidates = {}, {}
      for _, move in ipairs(baseMoves) do nativeMoves[move] = true end
      for _, move in ipairs(eggs) do
        if type(move) == "number" and move > 0 and not nativeMoves[move] then
          candidates[#candidates + 1] = move
        end
      end
      if #candidates > 0 then
        specialMove = candidates[random(1, #candidates)]
        moves = { specialMove }
        for i = math.max(1, #baseMoves - 2), #baseMoves do
          moves[#moves + 1] = baseMoves[i]
        end
      end
    end
  end
  return { speciesId = row.species, level = wildLevel, ivs = ivs, moves = moves }, potential, specialMove
end

return Survey
