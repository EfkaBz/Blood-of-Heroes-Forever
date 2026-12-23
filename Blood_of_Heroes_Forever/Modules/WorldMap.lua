-- Blood of Heroes (Forever): world map layer
-- spawn icons, the loop drawn as lines, chevrons flowing in the walking direction, the leg from
-- you to the next spot in gold, and a pulsing ring on that spot
local _, ns = ...
local L = ns.L
local S = ns.Skin

local WHITE = "Interface\\Buttons\\WHITE8x8"
local LINE_PX = 2.2       -- route line thickness on screen
local CHEVRON_GAP = 26    -- canvas px between two chevrons
local CHEVRON_SPEED = 22  -- canvas px per second
local MAX_CHEVRONS = 260
local BRIGHT_LEGS = 4     -- legs after the target drawn brighter

local holder, canvas
local pins, pinPool = {}, {}
local lines, nLines = {}, 0
local chevrons = {}
local playerLegs = {}       -- { glow, line } pairs: you -> waypoints -> next spot
local ring
local EMPTY = {}

local function playerLine(i)
  local p = playerLegs[i]
  if not p then
    local glow = holder:CreateLine(nil, "OVERLAY", nil, 1)
    glow:SetTexture(WHITE)
    glow:SetBlendMode("ADD")
    local line = holder:CreateLine(nil, "OVERLAY", nil, 2)
    line:SetTexture(WHITE)
    p = { glow, line }
    playerLegs[i] = p
  end
  return p[1], p[2]
end
local poly, polyLen = {}, 0 -- loop in canvas px, from the target in the walking direction
local lastSig

local function getCanvas()
  if WorldMapFrame.GetCanvas then
    local ok, c = pcall(WorldMapFrame.GetCanvas, WorldMapFrame)
    if ok and c then return c end
  end
  if WorldMapFrame.ScrollContainer then
    return WorldMapFrame.ScrollContainer.Child or WorldMapFrame.ScrollContainer
  end
end

-- frame level of our layer: above all of the map's own layers. The explored terrain is drawn at
-- canvas + 2000 and up (OpenMap's stitched art just over it): anything lower is hidden under it
local function plain(v)
  return type(v) == "number" and not (issecretvalue and issecretvalue(v)) and v or nil
end

local function layerLevel()
  local level = (plain(canvas:GetFrameLevel()) or 0) + 2600
  local manager = WorldMapFrame.GetPinFrameLevelsManager and WorldMapFrame:GetPinFrameLevelsManager()
  if manager and manager.GetValidFrameLevel then
    local ok, top = pcall(manager.GetValidFrameLevel, manager, "PIN_FRAME_LEVEL_TOPMOST", 1000)
    top = ok and plain(top)
    if top and top + 1 > level then level = top + 1 end
  end
  return math.min(level, 8900) -- (under the map addons' menus, from 9000)
end

-- 0-1 position of a spot on a map, or nil
local function mapXY(spot, mapID)
  if spot.zone == mapID then return spot.mx / 100, spot.my / 100 end
  spot.mapPos = spot.mapPos or {}
  local c = spot.mapPos[mapID]
  if c == nil then
    local x, y = ns.MapPosFromWorld(spot.cont, spot.x, spot.y, mapID)
    c = x and { x, y } or false
    spot.mapPos[mapID] = c
  end
  if c then return c[1], c[2] end
end

-- segment clipped to the map (Liang-Barsky), or nil when outside
local function clip(x1, y1, x2, y2)
  local t0, t1 = 0, 1
  local dx, dy = x2 - x1, y2 - y1
  local p = { -dx, dx, -dy, dy }
  local q = { x1, 1 - x1, y1, 1 - y1 }
  for i = 1, 4 do
    if p[i] == 0 then
      if q[i] < 0 then return end
    else
      local r = q[i] / p[i]
      if p[i] < 0 then
        if r > t1 then return end
        if r > t0 then t0 = r end
      else
        if r < t0 then return end
        if r < t1 then t1 = r end
      end
    end
  end
  return x1 + t0 * dx, y1 + t0 * dy, x1 + t1 * dx, y1 + t1 * dy
end

-- Pins -------------------------------------------------------------------
local function pinTooltip(self)
  local s = self.spot
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  GameTooltip:AddLine("Blood of Heroes", 1, 0.55, 0.25)
  GameTooltip:AddLine(("%s  (%.1f, %.1f)"):format(ns.ZoneName(s.zone), s.mx, s.my), 1, 1, 1)
  if #s.members > 1 then GameTooltip:AddLine(L["%d spawn points here"]:format(#s.members), 0.8, 0.8, 0.8) end
  local looted = ns.db.loots[s.key]
  if looted then GameTooltip:AddLine(L["Looted here: %d"]:format(looted), 1, 0.82, 0) end
  local d = ns.DistanceTo(s)
  if d then GameTooltip:AddLine(L["%d yd"]:format(d), 0.8, 0.8, 0.8) end
  local left = ns.CheckedLeft(s)
  if left then
    GameTooltip:AddLine(L["Checked - back in %d:%02d"]:format(left / 60, left % 60), 0.6, 0.6, 0.6)
  end
  if ns.Target() == s then GameTooltip:AddLine(L["Next spot"], 1, 0.63, 0.25) end
  GameTooltip:AddLine(" ")
  if ns.RouteOn() then GameTooltip:AddLine(L["Click: go there next"], 0.5, 1, 0.5) end
  GameTooltip:AddLine(left and L["Right-click: mark as not checked"] or L["Right-click: mark as checked"], 0.5, 1, 0.5)
  GameTooltip:Show()
end

local function acquirePin()
  local pin = tremove(pinPool)
  if not pin then
    pin = CreateFrame("Button", nil, holder)
    pin.glow = pin:CreateTexture(nil, "BACKGROUND")
    pin.glow:SetTexture(ns.MEDIA .. "Glow")
    pin.glow:SetBlendMode("ADD")
    pin.glow:SetPoint("CENTER")
    pin.glow:SetVertexColor(1, 0.3, 0.1, 0.55)
    pin.icon = pin:CreateTexture(nil, "ARTWORK")
    pin.icon:SetAllPoints()
    pin.icon:SetTexture(ns.PIN_ICON)
    pin:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    pin:SetScript("OnEnter", function(self)
      pinTooltip(self)
      self.glow:SetAlpha(1)
    end)
    pin:SetScript("OnLeave", function(self)
      GameTooltip:Hide()
      self.glow:SetAlpha(self.glowAlpha or 0)
    end)
    pin:SetScript("OnClick", function(self, button)
      if button == "RightButton" then
        if ns.CheckedLeft(self.spot) then ns.db.checked[self.spot.key] = nil
        else ns.db.checked[self.spot.key] = time() end
        ns.Refresh()
      elseif ns.RouteOn() then
        ns.SetTargetSpot(self.spot)
      end
      if self:IsMouseOver() then pinTooltip(self) end
    end)
  end
  pin:SetParent(holder)
  pins[#pins + 1] = pin
  return pin
end

local function releasePins()
  for _, pin in ipairs(pins) do
    pin:Hide()
    pin:ClearAllPoints()
    pinPool[#pinPool + 1] = pin
  end
  wipe(pins)
end

-- Lines ------------------------------------------------------------------
local function line(i)
  local l = lines[i]
  if not l then
    l = holder:CreateLine(nil, "ARTWORK")
    l:SetTexture(WHITE)
    lines[i] = l
  end
  return l
end

local function drawLine(x1, y1, x2, y2, w, h, thick, r, g, b, a)
  nLines = nLines + 1
  local l = line(nLines)
  l:SetStartPoint("TOPLEFT", canvas, x1 * w, -y1 * h)
  l:SetEndPoint("TOPLEFT", canvas, x2 * w, -y2 * h)
  l:SetThickness(thick)
  l:SetVertexColor(r, g, b, a)
  l:Show()
end

local function chevron(i)
  local c = chevrons[i]
  if not c then
    c = holder:CreateTexture(nil, "OVERLAY")
    c:SetTexture(ns.MEDIA .. "Chevron")
    c:SetBlendMode("ADD")
    chevrons[i] = c
  end
  return c
end

local function hideDynamic()
  for i = 1, #chevrons do chevrons[i]:Hide() end
  for _, p in ipairs(playerLegs) do p[1]:Hide(); p[2]:Hide() end
  if ring then ring:Hide() end
end

local function canvasScale()
  local s = canvas and canvas:GetScale() or 1
  return (s and s > 0) and s or 1
end

-- Static layer: pins and loop lines ----------------------------------------
local function draw(mapID, w, h)
  releasePins()
  for i = 1, nLines do lines[i]:Hide() end
  nLines = 0
  wipe(poly)
  polyLen = 0

  local db = ns.db
  local onMap = ns.MAPS[mapID]
  local routeOn = ns.RouteOn()
  local target = ns.Target()
  local thick = LINE_PX / canvasScale()

  -- loop lines
  if onMap and routeOn and db.mapRoute then
    local tour = ns.Tour()
    local n = #tour
    for i = 1, n do
      local a, b = tour[i], tour[i % n + 1]
      local dim = ns.IsChecked(a) and ns.IsChecked(b)
      -- the leg walks around mountains through its waypoints
      local from = a
      local via = ns.Leg(a, b)
      for k = 1, #via + 1 do
        local to = via[k] or b
        local x1, y1 = mapXY(from, mapID)
        local x2, y2 = mapXY(to, mapID)
        if x1 and x2 then
          local cx1, cy1, cx2, cy2 = clip(x1, y1, x2, y2)
          if cx1 then
            drawLine(cx1, cy1, cx2, cy2, w, h, thick * 3.2, 1, 0.25, 0.08, dim and 0.06 or 0.16) -- glow
            drawLine(cx1, cy1, cx2, cy2, w, h, thick, 1, 0.38, 0.16, dim and 0.3 or 0.8)
          end
        end
        from = to
      end
    end

    -- the loop in walking order from the target (waypoints included), for the chevrons
    local start
    for i, s in ipairs(tour) do if s == target then start = i end end
    if start then
      local step = db.reverse and -1 or 1
      local function add(s, leg)
        local x, y = mapXY(s, mapID)
        if not x then return end
        local p = { x = x * w, y = y * h, d = 0, leg = leg }
        local prev = poly[#poly]
        if prev then
          local dx, dy = p.x - prev.x, p.y - prev.y
          polyLen = polyLen + math.sqrt(dx * dx + dy * dy)
        end
        p.d = polyLen
        poly[#poly + 1] = p
      end
      local prevSpot
      for k = 0, n do
        local s = tour[((start - 1 + k * step) % n) + 1]
        if prevSpot then
          for _, v in ipairs(ns.Leg(prevSpot, s)) do add(v, k) end
        end
        add(s, k)
        prevSpot = s
      end
    end
  end

  -- pins
  if onMap and db.pins then
    local size = ns.PinSize()
    local level = layerLevel() + 1
    for _, s in ipairs(ns.Spots()) do
      local x, y = mapXY(s, mapID)
      if x and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
        local pin = acquirePin()
        pin.spot = s
        pin:SetFrameLevel(level)
        local isTarget = s == target
        local checked = ns.IsChecked(s)
        local sz = isTarget and size * 1.5 or size
        pin:SetSize(sz, sz)
        pin.glow:SetSize(sz * 2.6, sz * 2.6)
        pin.glowAlpha = isTarget and 1 or 0
        pin.glow:SetAlpha(pin.glowAlpha)
        pin.icon:SetDesaturated(checked and true or false)
        pin:SetAlpha(checked and 0.4 or 1)
        pin:ClearAllPoints()
        pin:SetPoint("CENTER", canvas, "TOPLEFT", x * w, -y * h)
        pin:Show()
        if isTarget then pin:SetFrameLevel(level + 2) end
      end
    end
  end
end

-- Dynamic layer: player leg, chevrons, target ring (every frame while the map is open) --
local clock = 0
local function animate(elapsed)
  clock = clock + elapsed
  local mapID = WorldMapFrame:GetMapID()
  local target = ns.Target()
  if not (target and ns.MAPS[mapID] and ns.db.mapRoute and canvas) then hideDynamic() return end
  local w, h = canvas:GetSize()
  local scale = canvasScale()
  local thick = LINE_PX / scale

  -- you -> next spot
  local tx, ty = mapXY(target, mapID)
  local pos = C_Map.GetPlayerMapPosition(mapID, "player")
  local px, py
  if pos then px, py = pos:GetXY() end
  local usedLegs = 0
  if tx and px and (px ~= 0 or py ~= 0) then
    -- around the mountains through the waypoints
    local via = EMPTY
    local cont, wx, wy = ns.PlayerWorldPos()
    if cont then _, via = ns.PathFromPlayer(target, cont, wx, wy) end
    local pulse = 0.75 + 0.25 * math.sin(clock * 4)
    local fx, fy = px, py
    for k = 1, #via + 1 do
      local nx, ny
      if via[k] then nx, ny = mapXY(via[k], mapID) else nx, ny = tx, ty end
      if not nx then break end
      local x1, y1, x2, y2 = clip(fx, fy, nx, ny)
      if x1 then
        usedLegs = usedLegs + 1
        local glow, leg = playerLine(usedLegs)
        glow:SetStartPoint("TOPLEFT", canvas, x1 * w, -y1 * h)
        glow:SetEndPoint("TOPLEFT", canvas, x2 * w, -y2 * h)
        glow:SetThickness(thick * 5)
        glow:SetVertexColor(1, 0.7, 0.2, 0.22 * pulse)
        glow:Show()
        leg:SetStartPoint("TOPLEFT", canvas, x1 * w, -y1 * h)
        leg:SetEndPoint("TOPLEFT", canvas, x2 * w, -y2 * h)
        leg:SetThickness(thick * 1.6)
        leg:SetVertexColor(1, 0.82, 0.35, pulse)
        leg:Show()
      end
      fx, fy = nx, ny
    end
  end
  for i = usedLegs + 1, #playerLegs do playerLegs[i][1]:Hide(); playerLegs[i][2]:Hide() end

  -- pulsing ring on the next spot
  if tx and ns.db.pins then
    local p = (clock % 1.4) / 1.4
    local size = ns.PinSize() * (1.6 + 2.2 * p)
    ring:SetSize(size, size)
    ring:SetAlpha(0.9 * (1 - p))
    ring:ClearAllPoints()
    ring:SetPoint("CENTER", canvas, "TOPLEFT", tx * w, -ty * h)
    ring:Show()
  else
    ring:Hide()
  end

  -- chevrons flowing along the loop, brighter on the next legs
  local used = 0
  if #poly > 1 and polyLen > 0 then
    local gap = CHEVRON_GAP / math.sqrt(scale)
    local offset = (clock * CHEVRON_SPEED / math.sqrt(scale)) % gap
    local seg = 2
    local size = 9 / math.sqrt(scale)
    local d = offset
    while d < polyLen and used < MAX_CHEVRONS do
      while seg < #poly and poly[seg].d < d do seg = seg + 1 end
      local a, b = poly[seg - 1], poly[seg]
      local segLen = b.d - a.d
      if segLen > 0 then
        local t = (d - a.d) / segLen
        local x, y = a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t
        if x >= 0 and x <= w and y >= 0 and y <= h then
          used = used + 1
          local c = chevron(used)
          c:SetSize(size, size)
          c:ClearAllPoints()
          c:SetPoint("CENTER", canvas, "TOPLEFT", x, -y)
          -- the texture points up; screen y grows upward
          c:SetRotation(math.atan2(-(b.y - a.y), b.x - a.x) - math.pi / 2)
          local near = b.leg <= BRIGHT_LEGS
          if near then c:SetVertexColor(1, 0.85, 0.4, 0.95) else c:SetVertexColor(1, 0.45, 0.2, 0.45) end
          c:Show()
        end
      end
      d = d + gap
    end
  end
  for i = used + 1, #chevrons do chevrons[i]:Hide() end
end

-- Refresh ------------------------------------------------------------------
function ns.RefreshMap(force)
  if not WorldMapFrame or not WorldMapFrame:IsShown() then return end
  canvas = getCanvas()
  if not canvas then return end
  if not holder then
    -- (the map's own strata: above its icons, under menus and tooltips)
    holder = CreateFrame("Frame", nil, canvas)
    ring = holder:CreateTexture(nil, "OVERLAY", nil, 3)
    ring:SetTexture(ns.MEDIA .. "Ring")
    ring:SetBlendMode("ADD")
    ring:SetVertexColor(1, 0.6, 0.2)
    holder:SetScript("OnUpdate", function(_, e) animate(e) end)
  end
  if holder:GetParent() ~= canvas then holder:SetParent(canvas) end
  local level = layerLevel()
  if plain(holder:GetFrameLevel()) ~= level then holder:SetFrameLevel(level) end
  holder:SetAllPoints(canvas)
  holder:Show()

  local mapID = WorldMapFrame:GetMapID()
  local w, h = canvas:GetSize()
  if not mapID or not w or w == 0 or h == 0 then return end
  local sig = table.concat({ mapID, math.floor(w), math.floor(h), canvasScale(), ns.PinSize(), tostring(ns.db.pins),
    tostring(ns.db.mapRoute), tostring(ns.RouteOn()) }, "|")
  if not force and sig == lastSig then return end
  lastSig = sig
  draw(mapID, w, h)
end

function ns.InitWorldMap()
  if not WorldMapFrame then return end
  local ticker
  WorldMapFrame:HookScript("OnShow", function()
    ns.RefreshMap(true)
    -- safety net: the canvas may not be ready on the first try, and zooming changes the line width
    if not ticker then ticker = C_Timer.NewTicker(0.5, function() ns.RefreshMap() end) end
  end)
  WorldMapFrame:HookScript("OnHide", function()
    if ticker then ticker:Cancel(); ticker = nil end
    lastSig = nil
  end)
  hooksecurefunc(WorldMapFrame, "SetMapID", function() C_Timer.After(0.05, function() ns.RefreshMap(true) end) end)
end
