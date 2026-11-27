-- Blood of Heroes (Forever): walking paths around terrain the route can't cross
-- Each obstacle (Data\Barriers.lua) is a polygon; its corners, pushed a little outward, are the
-- waypoints of a visibility graph. A leg whose straight line crosses an obstacle takes the
-- shortest way through those waypoints (Dijkstra).
local _, ns = ...

local OFFSET = 0.9      -- map %: how far outside a corner its waypoint is
local CACHE_TIME = 0.2  -- seconds a path from the player is reused
local sqrt = math.sqrt

local edges             -- { {cont, ax, ay, bx, by}, ... } obstacle sides in world yards
local nodes             -- waypoints { zone, mx, my, cont, x, y, isWaypoint }
local nodeVis           -- nodeVis[i][j] = distance when i sees j
local legCache = {}

local function d(a, b)
  local dx, dy = a.x - b.x, a.y - b.y
  return sqrt(dx * dx + dy * dy)
end

-- true when segments ab and cd cross (touching doesn't count)
local function cross(ax, ay, bx, by, cx, cy, dx, dy)
  local d1 = (bx - ax) * (cy - ay) - (by - ay) * (cx - ax)
  local d2 = (bx - ax) * (dy - ay) - (by - ay) * (dx - ax)
  if (d1 > 0 and d2 > 0) or (d1 < 0 and d2 < 0) then return false end
  local d3 = (dx - cx) * (ay - cy) - (dy - cy) * (ax - cx)
  local d4 = (dx - cx) * (by - cy) - (dy - cy) * (bx - cx)
  if (d3 > 0 and d4 > 0) or (d3 < 0 and d4 < 0) then return false end
  return d1 ~= d2 and d3 ~= d4 and not (d1 == 0 or d2 == 0 or d3 == 0 or d4 == 0)
end

local function inside(poly, x, y)
  local n, j, isIn = #poly, #poly, false
  for i = 1, n do
    local xi, yi, xj, yj = poly[i][1], poly[i][2], poly[j][1], poly[j][2]
    if (yi > y) ~= (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi) + xi then isIn = not isIn end
    j = i
  end
  return isIn
end

local function build()
  edges, nodes, nodeVis = {}, {}, {}
  for zone, polys in pairs(ns.BARRIERS or {}) do
    for _, poly in ipairs(polys) do
      local n = #poly
      local world = {}
      for i, p in ipairs(poly) do
        local cont, x, y = ns.WorldPos(zone, p[1] / 100, p[2] / 100)
        if not cont then world = nil break end
        world[i] = { cont = cont, x = x, y = y }
      end
      if world then
        for i = 1, n do
          local a, b = world[i], world[i % n + 1]
          edges[#edges + 1] = { a.cont, a.x, a.y, b.x, b.y }
        end
        -- orientation (shoelace) tells which side is outside
        local area = 0
        for i = 1, n do
          local p, q = poly[i], poly[i % n + 1]
          area = area + p[1] * q[2] - q[1] * p[2]
        end
        local sign = area > 0 and 1 or -1
        for i = 1, n do
          local prev, cur, nxt = poly[(i - 2) % n + 1], poly[i], poly[i % n + 1]
          -- outward normals of the two sides meeting here
          local function normal(p, q)
            local ex, ey = q[1] - p[1], q[2] - p[2]
            local len = sqrt(ex * ex + ey * ey)
            return sign * ey / len, -sign * ex / len
          end
          local n1x, n1y = normal(prev, cur)
          local n2x, n2y = normal(cur, nxt)
          local ox, oy = n1x + n2x, n1y + n2y
          local len = sqrt(ox * ox + oy * oy)
          if len > 0.01 then
            local off = poly.offset or OFFSET
            local mx, my = cur[1] + ox / len * off, cur[2] + oy / len * off
            local free = true
            for _, other in ipairs(polys) do
              if inside(other, mx, my) then free = false end
            end
            if free then
              local cont, x, y = ns.WorldPos(zone, mx / 100, my / 100)
              if cont then
                nodes[#nodes + 1] = { zone = zone, mx = mx, my = my, cont = cont, x = x, y = y, isWaypoint = true }
              end
            end
          end
        end
      end
    end
  end
end

-- true when nothing blocks the straight line from a to b
local function clear(a, b)
  if a.cont ~= b.cont then return true end
  for _, e in ipairs(edges) do
    if e[1] == a.cont and cross(a.x, a.y, b.x, b.y, e[2], e[3], e[4], e[5]) then return false end
  end
  return true
end
ns.Clear = clear

local function ensure()
  if edges then return end
  build()
  for i, a in ipairs(nodes) do
    nodeVis[i] = {}
    for j, b in ipairs(nodes) do
      if i ~= j and a.cont == b.cont and clear(a, b) then nodeVis[i][j] = d(a, b) end
    end
  end
end

-- shortest walking path from a to b: distance, and the waypoints in between (nil = straight)
local function path(a, b)
  ensure()
  if #edges == 0 or a.cont ~= b.cont or clear(a, b) then return d(a, b) end
  local n = #nodes
  local dist, prev, done = {}, {}, {}
  for i, nd in ipairs(nodes) do
    if nd.cont == a.cont and clear(a, nd) then dist[i] = d(a, nd) end
  end
  local best, bestLast
  for _ = 1, n do
    local u, ud
    for i = 1, n do
      if not done[i] and dist[i] and (not ud or dist[i] < ud) then u, ud = i, dist[i] end
    end
    if not u or (best and ud >= best) then break end
    done[u] = true
    if clear(nodes[u], b) then
      local total = ud + d(nodes[u], b)
      if not best or total < best then best, bestLast = total, u end
    end
    for v, w in pairs(nodeVis[u]) do
      if not done[v] and (not dist[v] or ud + w < dist[v]) then dist[v], prev[v] = ud + w, u end
    end
  end
  if not best then return d(a, b) end -- (no way round: straight line)
  local via, i = {}, bestLast
  while i do
    table.insert(via, 1, nodes[i])
    i = prev[i]
  end
  return best, via
end

-- walking distance between two spots (cached), for the loop optimization
function ns.PathDist(a, b)
  local row = legCache[a]
  if not row then row = {}; legCache[a] = row end
  local c = row[b]
  if not c then
    local len, via = path(a, b)
    c = { len = len, via = via or false }
    row[b] = c
    local back = legCache[b] or {}
    legCache[b] = back
    if not back[a] then
      local rev = false
      if via then
        rev = {}
        for k = #via, 1, -1 do rev[#rev + 1] = via[k] end
      end
      back[a] = { len = len, via = rev }
    end
  end
  return c.len
end

-- waypoints between two spots (empty when straight)
local EMPTY = {}
function ns.Leg(a, b)
  ns.PathDist(a, b)
  return legCache[a][b].via or EMPTY
end

-- path from the player to a spot: total distance, waypoints (reused for a short while)
local last = {}
function ns.PathFromPlayer(target, cont, px, py)
  local now = GetTime()
  if last.target == target and last.cont == cont and now - last.time < CACHE_TIME then
    -- keep the waypoints, refresh the distance
    local first = last.via[1] or target
    local dx, dy = first.x - px, first.y - py
    local rest = 0
    for k = 1, #last.via do rest = rest + d(last.via[k], last.via[k + 1] or target) end
    return sqrt(dx * dx + dy * dy) + rest, last.via
  end
  local len, via = path({ cont = cont, x = px, y = py }, target)
  last.target, last.cont, last.time, last.via = target, cont, now, via or EMPTY
  return len, last.via
end
