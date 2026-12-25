local View = {}

local ink = { 0.06, 0.09, 0.15, 1 }
local panel = { 0.10, 0.15, 0.23, 1 }
local picked = { 0.15, 0.24, 0.33, 1 }
local white = { 0.92, 0.96, 1, 1 }
local muted = { 0.65, 0.75, 0.83, 1 }
local aqua = { 0.36, 0.90, 0.83, 1 }
local amber = { 1, 0.80, 0.42, 1 }
local visibleRows = 6
local logicalWidth, logicalHeight = 240, 160
local font
local smallFace, normalFace = { font = "small" }, { font = "normal" }
function View.setFont(gameFont) font = gameFont end

local function beginOverlay(viewport)
  local width, height = viewport.gameWidth, viewport.gameHeight
  if width <= 0 or height <= 0 then return end

  local g = love.graphics
  local sx, sy = width / logicalWidth, height / logicalHeight
  g.push("all")
  g.origin()
  g.setShader()
  g.setBlendMode("alpha")
  g.setScissor(viewport.gameX, viewport.gameY, width, height)
  g.translate(viewport.gameX, viewport.gameY)
  g.scale(sx, sy)
  return g
end

local function box(g, color, x, y, w, h)
  g.setColor(color)
  g.rectangle("fill", x, y, w, h)
end

local function printAt(g, color, value, x, y, width, align, face)
  face = face or smallFace
  if width and align == "right" then x = x + width - font.measure(value, face) end
  font.draw(value, x, y, {
    font = face.font, maxWidth = width or 240,
    colors = { fg = color, shadow = { 0, 0, 0, 0 }, bg = { 0, 0, 0, 0 } },
  })
end

local function showName(name, width)
  if font.measure(name, smallFace) <= width then return name end
  local result = ""
  for character in name:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
    if font.measure(result .. character .. "...", smallFace) > width then break end
    result = result .. character
  end
  return result .. "..."
end

local function mixColor(a, b, amount)
  return {
    a[1] + (b[1] - a[1]) * amount,
    a[2] + (b[2] - a[2]) * amount,
    a[3] + (b[3] - a[3]) * amount, 1,
  }
end

local function menuColors(fill)
  local light = fill[1] * 0.2126 + fill[2] * 0.7152 + fill[3] * 0.0722 > 0.53
  local text = light and { 0.08, 0.12, 0.18, 1 } or { 0.96, 0.98, 1, 1 }
  local accent = light and { 0.02, 0.32, 0.30, 1 } or { 0.45, 0.98, 0.88, 1 }
  local signal = light and { 0.48, 0.27, 0.02, 1 } or amber
  return {
    background = fill, panel = fill, text = text, accent = accent, signal = signal,
    muted = mixColor(fill, text, 0.78),
    selected = mixColor(fill, text, 0.16),
  }
end

function View.menu(rows, chainFor, search, cancel, close, frameType, drawFrame, windowFill, frontPic)
  local cursor, first, hint = 1, 1, nil
  local lastSpecies, lastPic
  local caught, known = 0, 0
  for _, row in ipairs(rows) do
    if row.caught then caught = caught + 1 end
    if row.known then known = known + 1 end
  end

  local function move(amount)
    if #rows == 0 then return end
    cursor = math.max(1, math.min(#rows, cursor + amount))
    if cursor < first then first = cursor end
    if cursor >= first + visibleRows then first = cursor - visibleRows + 1 end
    hint = nil
  end

  return {
    isMenu = true,
    handleInput = function(input)
      if input:wasPressed("up") then move(-1)
      elseif input:wasPressed("down") then move(1)
      elseif input:wasPressed("left") then move(-visibleRows)
      elseif input:wasPressed("right") then move(visibleRows)
      elseif input:wasPressed("a") then
        local _, message = search(rows[cursor])
        hint = message
      elseif input:wasPressed("select") then cancel()
      elseif input:wasPressed("b") or input:wasPressed("start") then close() end
    end,
    drawOverlay = function(viewport)
      local g = beginOverlay(viewport)
      if not g then return end
      local colors = menuColors(windowFill())
      local white, muted, aqua, amber = colors.text, colors.muted, colors.accent, colors.signal
      local panel, picked = colors.panel, colors.selected
      box(g, colors.background, 0, 0, logicalWidth, logicalHeight)
      local selectedFrame = frameType()
      -- Frame the entire window, including the title and controls.
      drawFrame(selectedFrame, 1, 1, 28, 18)
      box(g, colors.background, 8, 8, 224, 144)
      printAt(g, white, "Hoenn Navi-Dex", 12, 8, nil, nil, normalFace)
      printAt(g, muted, string.format("%d caught / %d local", caught, #rows), 134, 10, 94, "right")
      printAt(g, aqua, "LOCAL SPECIES", 12, 19)
      -- Native frames use 8-pixel tiles and draw their border outside the content.
      -- Keep the frame on the same transform as the high-resolution text.
      drawFrame(selectedFrame, 2, 5, 13, 10)
      drawFrame(selectedFrame, 17, 5, 11, 10)
      box(g, panel, 16, 40, 104, 80)
      box(g, panel, 136, 40, 88, 80)
      for i = first, math.min(#rows, first + visibleRows - 1) do
        local row, y = rows[i], 43 + (i - first) * 12
        if i == cursor then box(g, picked, 17, y + 2, 102, 11) end
        box(g, row.caught and aqua or row.known and amber or muted, 20, y + 6, 3, 3)
        printAt(g, row.known and white or muted, showName(row.name, 88), 28, y)
      end
      local row = rows[cursor]
      if row then
        local pic
        if row.known then
          if lastSpecies ~= row.species then
            lastSpecies, lastPic = row.species, frontPic(row.species)
          end
          pic = lastPic
        end
        if pic and pic.image then
          local w, h = pic.w or 64, pic.h or 64
          local scale = math.min(48 / w, 48 / h)
          g.setColor(1, 1, 1, 1)
          g.draw(pic.image, 180 - w * scale / 2, 42 + (48 - h * scale) / 2, 0, scale, scale)
          local status = row.caught and "CAUGHT" or "SEEN"
          printAt(g, aqua, showName(status .. " / " .. table.concat(row.labels, "/"), 80), 140, 87, 80)
          printAt(g, muted, "Search rank " .. row.rank, 140, 97, 80)
        else
          printAt(g, aqua, row.caught and "CAUGHT" or row.known and "SEEN" or "UNKNOWN", 140, 43)
          printAt(g, white, table.concat(row.labels, " / "), 140, 55, 80)
          printAt(g, muted, row.known and "Search rank " .. row.rank or "Encounter to identify", 140, 80, 80)
        end
        if row.known then
          local chain = chainFor(row.species)
          printAt(g, chain > 0 and amber or muted, "Chain " .. chain, 140, pic and pic.image and 107 or 100)
        end
        printAt(g, muted, cursor .. "/" .. #rows, 82, 19, 38, "right")
      else
        printAt(g, muted, "No wild species logged here.", 20, 46, 96)
      end
      if hint then printAt(g, amber, hint, 12, 125, 216)
      elseif #rows > 0 then printAt(g, muted, known .. " identified in this area", 12, 125) end
      box(g, picked, 8, 138, 224, 14)
      printAt(g, white, "A  Track     B  Close     SELECT  Cancel signal", 12, 137)
      g.pop()
    end,
  }
end

local headings = { up = "N", down = "S", left = "W", right = "E" }

local function hudFrame(g, frameType, drawFrame, windowFill, height)
  local colors = menuColors(windowFill())
  drawFrame(frameType(), 2, 2, 17, height)
  box(g, colors.background, 16, 16, 136, height * 8)
  return colors
end

local function wrapTwo(text, width)
  local first, rest = "", ""
  for word in tostring(text):gmatch("%S+") do
    local candidate = first == "" and word or first .. " " .. word
    if rest == "" and font.measure(candidate, smallFace) <= width then first = candidate
    else rest = rest == "" and word or rest .. " " .. word end
  end
  return showName(first, width), showName(rest, width)
end

function View.hud(viewport, trace, notice, pokemon, chain, frameType, drawFrame, windowFill)
  local g = beginOverlay(viewport)
  if not g then return end
  if trace then
    local colors = hudFrame(g, frameType, drawFrame, windowFill, 4)
    local nextStep = trace.path[#trace.path]
    local distance = #trace.path
    local name = trace.anonymous and "Unknown signal" or pokemon.name(trace.species)
    local direction = nextStep and headings[nextStep.dir] or "Here"
    printAt(g, colors.accent, showName(name, 76), 20, 12)
    printAt(g, colors.text, direction .. "  " .. distance .. " step" .. (distance == 1 and "" or "s"), 98, 12, 50, "right")
    local detail = "Walk near the signal"
    if distance <= 4 then
      detail = "Lv " .. trace.encounter.level
      if trace.rank >= 3 then detail = detail .. "  /  Potential " .. trace.potential .. "/3" end
      if trace.rank >= 6 and trace.move then detail = detail .. "  /  Rare move" end
    end
    printAt(g, colors.text, showName(detail, 128), 20, 23)
    local footer = trace.steps .. " steps left"
    if chain > 0 then footer = footer .. "  /  Chain " .. chain end
    if trace.rank >= 6 and distance <= 2 and trace.move then
      footer = showName(pokemon.moveName(trace.move) or footer, 132)
    elseif trace.rank >= 8 and distance <= 2 and trace.ability > 0 then
      footer = showName(pokemon.abilityName(trace.ability) or footer, 132)
    end
    printAt(g, colors.muted, showName(footer, 128), 20, 34)
  elseif notice then
    local colors = hudFrame(g, frameType, drawFrame, windowFill, 3)
    local first, second = wrapTwo(notice.message, 128)
    printAt(g, colors.text, first, 20, 12)
    if second ~= "" then printAt(g, colors.muted, second, 20, 23) end
  end
  g.pop()
end

return View
