-- Blood of Heroes (Forever): farming loop
-- Spawn points are merged into spots, then joined into the shortest closed loop found
-- (nearest neighbor, then 2-opt and Or-opt on real distances in yards). The loop starts at
-- the spot nearest to you; spots you pass close to are checked and skipped for a while.
local _, ns = ...
local L = ns.L

local MERGE_YARDS = 12   -- spawn points closer than this are one spot
local LOOT_YARDS = 70    -- a Blood of Heroes looted this close to a spot is counted for it
local sqrt, floor = math.sqrt, math.floor

local spots              -- every spot { key, zone, mx, my (0-100), cont, x, y, members }
local tours = {}         -- scope key -> optimized loop (array of spots)
local tour = {}          -- loop being run
local tourKey
local idx = 1            -- target spot in the loop
local startIdx = 1       -- where this lap started (progress)
local laps = 0
-- time counts only while the route runs: elapsed = finished stretches, since = start of the current one
local session = { looted = 0, checked = 0, elapsed = 0, since = nil }
ns.Session = session

local function timerStart()
  if not session.since then session.since = GetTime() end
end

local function timerStop()
  if session.since then
    session.elapsed = session.elapsed + (GetTime() - session.since)
    session.since = nil
  end
end

local function dist(a, b)
  local dx, dy = a.x - b.x, a.y - b.y
  return sqrt(dx * dx + dy * dy)
end
ns.Dist = dist

-- Spots ------------------------------------------------------------------
local function buildSpots()
  spots = {}
  for _, s in ipairs(ns.SPAWNS) do
    local zone, mx, my = s[1], s[2], s[3]
    local cont, x, y = ns.WorldPos(zone, mx / 100, my / 100)
    if cont then
      local p = { x = x, y = y }
      local into
      for _, sp in ipairs(spots) do
        if sp.zone == zone and dist(sp, p) < MERGE_YARDS then into = sp break end
      end
      if into then
        local n = #into.members + 1
        into.members[n] = s
        into.x, into.y = into.x + (x - into.x) / n, into.y + (y - into.y) / n
        into.mx, into.my = into.mx + (mx - into.mx) / n, into.my + (my - into.my) / n
      else
        spots[#spots + 1] = {
          key = ("%d:%.1f:%.1f"):format(zone, mx, my),
          zone = zone, group = ns.ZoneGroup(zone) or zone, mx = mx, my = my, cont = cont, x = x, y = y, members = { s },
        }
      end
    end
  end
end

function ns.Spots()
  if not spots then buildSpots() end
  return spots
end

-- Loop optimization ------------------------------------------------------
local function tourLength(t)
  local n, len = #t, 0
  for i = 1, n do len = len + ns.PathDist(t[i], t[i % n + 1]) end
  return len
end

local function reverse(t, i, j)
  while i < j do
    t[i], t[j] = t[j], t[i]
    i, j = i + 1, j - 1
  end
end

local function twoOpt(t, D)
  local n = #t
  local improved, guard = true, 0
  while improved and guard < 200 do
    improved, guard = false, guard + 1
    for i = 1, n - 2 do
      local a, b = t[i], t[i + 1]
      local dab = D[a][b]
      for j = i + 2, n do
        if not (i == 1 and j == n) then
          local c, d = t[j], t[j % n + 1]
          if D[a][c] + D[b][d] < dab + D[c][d] - 0.01 then
            reverse(t, i + 1, j)
            b = t[i + 1]
            dab = D[a][b]
            improved = true
          end
        end
      end
    end
  end
end

-- moves chains of 1 to 3 spots between two other spots (either way round) when it is shorter
local function orOpt(t, D)
  local n = #t
  local improved, guard = true, 0
  while improved and guard < 50 do
    improved, guard = false, guard + 1
    for len = 1, 3 do
      local i = 1
      while i <= n - len + 1 and n > len + 2 do
        local s1, sL = t[i], t[i + len - 1]
        local prev, nxt = t[i - 1] or t[n], t[i + len] or t[1]
        local gain = D[prev][s1] + D[sL][nxt] - D[prev][nxt]
        local bestJ, bestCost, bestFlip
        for j = 1, n do
          local p, q = t[j], t[j % n + 1]
          -- edges touching the chain can't take it
          if (j < i - 1 or j > i + len - 1) and not (i == 1 and j == n) then
            local c1 = D[p][s1] + D[sL][q] - D[p][q]
            local c2 = D[p][sL] + D[s1][q] - D[p][q]
            if c1 < (bestCost or math.huge) then bestJ, bestCost, bestFlip = j, c1, false end
            if c2 < bestCost then bestJ, bestCost, bestFlip = j, c2, true end
          end
        end
        if bestJ and bestCost < gain - 0.01 then
          local chain = {}
          for k = 0, len - 1 do chain[#chain + 1] = t[i + k] end
          if bestFlip then reverse(chain, 1, #chain) end
          local after = t[bestJ] -- insert the chain right after this spot
          local rest = {}
          for k = 1, n do
            if k < i or k > i + len - 1 then rest[#rest + 1] = t[k] end
          end
          local out = {}
          for _, s in ipairs(rest) do
            out[#out + 1] = s
            if s == after then
              for _, c in ipairs(chain) do out[#out + 1] = c end
            end
          end
          for k = 1, n do t[k] = out[k] end
          improved = true
        else
          i = i + 1
        end
      end
    end
  end
end

local function solve(list)
  local n = #list
  if n < 4 then return { unpack(list) } end
  local D = {}
  for _, a in ipairs(list) do
    D[a] = {}
    for _, b in ipairs(list) do D[a][b] = ns.PathDist(a, b) end
  end
  -- nearest neighbor from the westernmost spot
  local start = list[1]
  for _, s in ipairs(list) do if s.y > start.y then start = s end end
  local t, used, cur = { start }, { [start] = true }, start
  for _ = 2, n do
    local best, bestD
    for _, s in ipairs(list) do
      if not used[s] and (not bestD or D[cur][s] < bestD) then best, bestD = s, D[cur][s] end
    end
    used[best] = true
    t[#t + 1] = best
    cur = best
  end
  for _ = 1, 3 do -- each pass can open new moves for the other
    local before = tourLength(t)
    twoOpt(t, D)
    orOpt(t, D)
    if tourLength(t) > before - 1 then break end
  end
  return t
end

local function scopeKey(zone)
  if ns.db.scope == "both" then return "both" end
  return ns.ZoneGroup(zone) or ns.WPL
end

local function getTour(key)
  if not tours[key] then
    local list = {}
    for _, s in ipairs(ns.Spots()) do
      if key == "both" or s.group == key then list[#list + 1] = s end
    end
    tours[key] = solve(list)
  end
  return tours[key]
end
ns.GetTour = getTour

-- length in yards of a loop, for the window
function ns.TourLength(key) return tourLength(getTour(key)) end

-- Checked spots ----------------------------------------------------------
local function cooldown() return (ns.db.cooldown or 5) * 60 end

function ns.IsChecked(spot)
  local t = ns.db.checked[spot.key]
  return t and time() - t < cooldown()
end

-- seconds left before a checked spot is back in the loop
function ns.CheckedLeft(spot)
  local t = ns.db.checked[spot.key]
  if t then
    local left = cooldown() - (time() - t)
    if left > 0 then return left end
  end
end

local function dir() return ns.db.reverse and -1 or 1 end
local function wrap(i) local n = #tour return ((i - 1) % n) + 1 end

-- next spot of the loop after i that isn't checked (when all are: the one back the soonest)
local function nextOpen(i)
  local n = #tour
  for k = 1, n do
    local j = wrap(i + k * dir())
    if not ns.IsChecked(tour[j]) then return j end
  end
  local best, bestLeft
  for j, s in ipairs(tour) do
    local left = ns.CheckedLeft(s) or 0
    if not bestLeft or left < bestLeft then best, bestLeft = j, left end
  end
  return best or wrap(i + dir())
end

local function nearestIndex(cont, px, py, openOnly)
  local best, bestD
  local here = { x = px, y = py }
  for i, s in ipairs(tour) do
    if s.cont == cont and not (openOnly and ns.IsChecked(s)) then
      local d = dist(here, s)
      if not bestD or d < bestD then best, bestD = i, d end
    end
  end
  return best
end

-- Route state ------------------------------------------------------------
function ns.RouteOn() return ns.db.routeOn and #tour > 0 end
function ns.Tour() return tour end
function ns.TourKey() return tourKey end
function ns.Target() return ns.RouteOn() and tour[idx] or nil end

-- spot after the target (the leg drawn after the current one)
function ns.AfterTarget()
  if not ns.RouteOn() then return end
  return tour[nextOpen(idx)]
end

-- position of the target in this lap (1..n), loop size, laps done
function ns.Progress()
  local n = #tour
  if n == 0 then return 0, 0, laps end
  local k = ((idx - startIdx) * dir()) % n
  return k + 1, n, laps
end

local function setTarget(i)
  local n = #tour
  if n == 0 then return end
  -- going past the lap's start spot = a lap done
  local before = ((idx - startIdx) * dir()) % n
  local after = ((i - startIdx) * dir()) % n
  if after < before then laps = laps + 1 end
  idx = i
  ns.Refresh()
end

-- (re)builds the loop for where the player is and aims at the nearest open spot
function ns.BuildRoute()
  local zone = ns.PlayerMap()
  tourKey = scopeKey(zone)
  tour = getTour(tourKey)
  local cont, px, py = ns.PlayerWorldPos()
  local i = cont and (nearestIndex(cont, px, py, true) or nearestIndex(cont, px, py)) or 1
  idx, startIdx, laps = i, i, 0
  ns.Refresh()
end

function ns.StartRoute()
  if not (C_Map and C_Map.GetWorldPosFromMapPos) then
    ns.Print(L["Route unavailable: this client has no world position API."])
    return
  end
  ns.db.routeOn = true
  timerStart()
  ns.BuildRoute()
  ns.Print(L["route started: %d spots, %d yards per lap."]:format(#tour, floor(tourLength(tour))))
end

function ns.StopRoute()
  ns.db.routeOn = false
  timerStop()
  ns.Refresh()
end

function ns.ToggleRoute()
  if ns.db.routeOn then ns.StopRoute() else ns.StartRoute() end
end

function ns.SkipTarget()
  if not ns.RouteOn() then return end
  ns.db.checked[tour[idx].key] = time()
  setTarget(nextOpen(idx))
end

function ns.SetReverse(on)
  ns.db.reverse = on and true or false
  if ns.RouteOn() then startIdx = idx; laps = 0 end
  ns.Refresh()
end

function ns.ReverseRoute() ns.SetReverse(not ns.db.reverse) end

function ns.NearestTarget()
  if not ns.RouteOn() then return end
  local cont, px, py = ns.PlayerWorldPos()
  local i = cont and nearestIndex(cont, px, py, true)
  if i then startIdx = i; idx = i; laps = 0 end
  ns.Refresh()
end

-- a spot clicked on the map becomes the next one (the lap restarts from it)
function ns.SetTargetSpot(spot)
  if not ns.RouteOn() then return end
  for i, s in ipairs(tour) do
    if s == spot then
      ns.db.checked[s.key] = nil
      startIdx, idx, laps = i, i, 0
      ns.Refresh()
      return
    end
  end
end

function ns.SetScope(scope)
  ns.db.scope = scope
  if ns.db.routeOn then ns.BuildRoute() else ns.Refresh() end
end

function ns.ResetChecked()
  wipe(ns.db.checked)
  ns.Refresh()
end

-- distance (yards) from the player to a spot, or nil (other continent / unknown)
function ns.DistanceTo(spot)
  local cont, px, py = ns.PlayerWorldPos()
  if cont and spot and cont == spot.cont then return dist({ x = px, y = py }, spot) end
end

-- in flight or dead you can't loot anything: spots you pass by don't count as checked
local function canCheck()
  return not (UnitOnTaxi("player") or UnitIsDeadOrGhost("player"))
end

-- Live update: spots you pass close to are checked; the target moves on --
local function update()
  if not ns.RouteOn() then return end
  local cont, px, py = ns.PlayerWorldPos()
  if not cont then return end

  -- "current zone" loop follows you into the other Plaguelands
  if ns.db.scope == "zone" then
    local zone = ns.PlayerMap()
    local g = ns.ZoneGroup(zone)
    if g and g ~= tourKey then ns.BuildRoute() return end
  end

  local here, r = { x = px, y = py }, ns.db.radius or 35
  local changed, reached = false, false
  local active = canCheck()
  for _, s in ipairs(tour) do
    if active and s.cont == cont and not ns.IsChecked(s) and dist(here, s) <= r then
      ns.db.checked[s.key] = time()
      session.checked = session.checked + 1
      changed = true
      if s == tour[idx] then reached = true end
    end
  end
  if reached then ns.PlaySound("MAP_PING") end
  -- the target was reached, or checked some other way (right-click on its icon, loot):
  -- move on, or the route would wait on a greyed-out spot until its cooldown ends
  local j = ns.IsChecked(tour[idx]) and nextOpen(idx) or idx
  if j ~= idx then
    setTarget(j)
  elseif changed then
    ns.Refresh()
  end
end

-- Loot detection: counts Blood of Heroes, per spot --------------------------
local ITEM_NAMES = { -- (lower case) the item's name in the client languages we know
  ["blood of heroes"] = true, ["sang de héros"] = true, ["sang des héros"] = true,
  ["sang de heros"] = true, ["heldenblut"] = true, ["blut der helden"] = true,
  ["sangre de héroes"] = true, ["sangue di eroi"] = true, ["sangue de heróis"] = true,
  ["кровь героев"] = true,
}

local function toPattern(fmt)
  if not fmt then return end
  local p = fmt:gsub("([%%%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")
  p = p:gsub("%%%%s", "(.+)"):gsub("%%%%d", "(%%d+)")
  return "^" .. p .. "$"
end

local LOOT_PATTERNS = {}
for _, g in ipairs({ "LOOT_ITEM_SELF_MULTIPLE", "LOOT_ITEM_SELF", "LOOT_ITEM_PUSHED_SELF_MULTIPLE", "LOOT_ITEM_PUSHED_SELF" }) do
  local p = toPattern(_G[g])
  if p then LOOT_PATTERNS[#LOOT_PATTERNS + 1] = p end
end

local function isBloodOfHeroes(link)
  local id = tonumber(link:match("item:(%d+)"))
  if id and ns.db.itemID then return id == ns.db.itemID end
  local name = link:match("%[(.-)%]")
  if name and ITEM_NAMES[name:lower()] then
    ns.db.itemID = id -- (matched by ID from now on, whatever the language)
    return true
  end
  return false
end

local function onLoot(msg)
  if type(msg) ~= "string" then return end
  for _, p in ipairs(LOOT_PATTERNS) do
    local link, count = msg:match(p)
    if link then
      if not isBloodOfHeroes(link) then return end
      count = tonumber(count) or 1
      session.looted = session.looted + count
      ns.db.stats.total = (ns.db.stats.total or 0) + count
      -- the spot it came from: the nearest one
      local cont, px, py = ns.PlayerWorldPos()
      local best, bestD
      if cont then
        local here = { x = px, y = py }
        for _, s in ipairs(ns.Spots()) do
          if s.cont == cont then
            local d = dist(here, s)
            if not bestD or d < bestD then best, bestD = s, d end
          end
        end
        if best and bestD <= LOOT_YARDS then
          ns.db.loots[best.key] = (ns.db.loots[best.key] or 0) + count
          if not ns.IsChecked(best) then session.checked = session.checked + 1 end
          ns.db.checked[best.key] = time()
          if ns.RouteOn() and tour[idx] == best then setTarget(nextOpen(idx)) end
        end
      end
      -- West / East always add up to the total: the zone you are in, else the nearest spot's
      local z = ns.ZoneGroup(ns.PlayerMap()) or (best and best.group)
      if z then ns.db.stats[z] = (ns.db.stats[z] or 0) + count end
      ns.PlaySound("LOOT_WINDOW_COIN_SOUND")
      if ns.FlashTracker then ns.FlashTracker() end
      ns.Refresh()
      return
    end
  end
end

-- time the route has run this session (seconds)
function ns.SessionTime()
  return session.elapsed + (session.since and (GetTime() - session.since) or 0)
end

-- looted per hour of route this session
function ns.LootRate()
  local hours = ns.SessionTime() / 3600
  if hours < 1 / 60 then return 0 end
  return session.looted / hours
end


function ns.ResetStats()
  session.looted, session.checked, session.elapsed = 0, 0, 0
  session.since = ns.db.routeOn and GetTime() or nil
  ns.db.stats = { total = 0 }
  wipe(ns.db.loots)
  ns.Refresh()
end

function ns.InitRoute()
  -- expired checks are forgotten
  local now, cd = time(), cooldown()
  for k, t in pairs(ns.db.checked) do
    if now - t >= cd then ns.db.checked[k] = nil end
  end

  local ev = CreateFrame("Frame")
  ns.RegisterEvents(ev, "CHAT_MSG_LOOT", "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD")
  ev:SetScript("OnEvent", function(_, event, msg)
    if event == "CHAT_MSG_LOOT" then
      -- (chat payloads can be secret values in combat on this client: never let it break)
      if issecretvalue and issecretvalue(msg) then return end
      pcall(onLoot, msg)
    elseif ns.db.routeOn and ns.db.scope == "zone" then
      local zone = ns.PlayerMap()
      local g = ns.ZoneGroup(zone)
      if g and g ~= tourKey then ns.BuildRoute() end
    end
  end)

  local elapsed, sinceExpire = 0, 0
  ev:SetScript("OnUpdate", function(_, e)
    elapsed, sinceExpire = elapsed + e, sinceExpire + e
    if elapsed < 0.2 then return end
    elapsed = 0
    update()
    -- spots coming back from their cooldown
    if sinceExpire > 5 then
      sinceExpire = 0
      local n, c = time(), cooldown()
      local back = false
      for k, t in pairs(ns.db.checked) do
        if n - t >= c then ns.db.checked[k] = nil; back = true end
      end
      if back then ns.Refresh() end
    end
  end)

  if ns.db.routeOn then
    C_Timer.After(1, function()
      if ns.db.routeOn then
        timerStart()
        ns.BuildRoute()
      end
    end)
  end
end
