local Route = {}

local directions = {
  { 0, -1, "up" }, { 1, 0, "right" }, { 0, 1, "down" }, { -1, 0, "left" },
}

local function tile(x, y) return x .. ":" .. y end

local function trace(node)
  local path = {}
  while node.parent do
    path[#path + 1] = node
    node = node.parent
  end
  return path -- The next step is at the end of the array.
end

function Route.find(x, y, canEnter, isTarget, radius, choose)
  local queue = { { x = x, y = y, distance = 0 } }
  local seen, choices = { [tile(x, y)] = true }, {}
  local index = 1
  while index <= #queue do
    local node = queue[index]
    index = index + 1
    if node.distance > 0 and isTarget(node.x, node.y, node.distance) then
      if not choose then return trace(node) end
      choices[#choices + 1] = node
    end
    if node.distance < radius then
      for _, dir in ipairs(directions) do
        local nx, ny = node.x + dir[1], node.y + dir[2]
        local key = tile(nx, ny)
        if not seen[key] and canEnter(node.x, node.y, nx, ny, dir[3]) then
          seen[key] = true
          queue[#queue + 1] = { x = nx, y = ny, distance = node.distance + 1, dir = dir[3], parent = node }
        end
      end
    end
  end
  if #choices == 0 then return nil end
  return trace(choices[choose(1, #choices)])
end

return Route
