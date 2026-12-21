-- Blood of Heroes (Forever): minimap layer
-- spawn icons, the loop as dots flowing in the walking direction, a brighter trail from you to
-- the next spot, and that spot kept on the edge when it is out of range
local _, ns = ...
local L = ns.L

local UPDATE_EVERY = 0.04  -- while the route runs (flowing dots, pulsing target)
local IDLE_EVERY = 0.25    -- route off: only the spawn icons follow you
local MAX_DOTS = 180

-- minimap diameter in yards for each zoom level
local MINIMAP_YARDS = {
  indoor = { [0] = 300, 240, 180, 120, 80, 50 },
  outdoor = { [0] = 466 + 2 / 3, 400, 333 + 1 / 3, 266 + 2 / 3, 200, 133 + 1 / 3 },
}

local layer
local pins, dots = {}, {}
local nPins, nDots = 0, 0
local clock = 0
local sqrt = math.sqrt

local function createPin()
  local p = CreateFrame("Button", nil, layer)
  p.glow = p:CreateTexture(nil, "BACKGROUND")
  p.glow:SetTexture(ns.MEDIA .. "Glow")
  p.glow:SetBlendMode("ADD")
  p.glow:SetPoint("CENTER")
  p.glow:SetVertexColor(1, 0.45, 0.15, 0.9)
  p.tex = p:CreateTexture(nil, "OVERLAY")
  p.tex:SetAllPoints()
  p.tex:SetTexture(ns.PIN_ICON)
  p:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  p:SetScript("OnEnter", function(self)
    local s = self.spot
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine("Blood of Heroes", 1, 0.55, 0.25)
    GameTooltip:AddLine(("%s  (%.1f, %.1f)"):format(ns.ZoneName(s.zone), s.mx, s.my), 1, 1, 1)
    if self.dist then GameTooltip:AddLine(L["%d yd"]:format(self.dist), 0.8, 0.8, 0.8) end
    local looted = ns.db.loots[s.key]
    if looted then GameTooltip:AddLine(L["Looted here: %d"]:format(looted), 1, 0.82, 0) end
    local left = ns.CheckedLeft(s)
    if left then GameTooltip:AddLine(L["Checked - back in %d:%02d"]:format(left / 60, left % 60), 0.6, 0.6, 0.6) end
    if ns.Target() == s then GameTooltip:AddLine(L["Next spot"], 1, 0.63, 0.25) end
    GameTooltip:Show()
  end)
  p:SetScript("OnLeave", function() GameTooltip:Hide() end)
  p:SetScript("OnClick", function(self, button)
    if button == "RightButton" then
      if ns.CheckedLeft(self.spot) then ns.db.checked[self.spot.key] = nil
      else ns.db.checked[self.spot.key] = time() end
      ns.Refresh()
    elseif ns.RouteOn() then
      ns.SetTargetSpot(self.spot)
    end
  end)
  return p
end

local function dot()
  nDots = nDots + 1
  local d = dots[nDots]
  if not d then
    d = layer:CreateTexture(nil, "ARTWORK")
    d:SetTexture(ns.MEDIA .. "Dot")
    dots[nDots] = d
  end
  return d
end

local function hideAll()
  for i = 1, #pins do pins[i]:Hide() end
  for i = 1, #dots do dots[i]:Hide() end
end

function ns.RefreshMinimap()
  if not layer then return end
  nPins, nDots = 0, 0
  local db = ns.db
  local cont, px, py = ns.PlayerWorldPos()
  if not cont or not Minimap:IsVisible() or not (db.minimapPins or (db.minimapRoute and ns.RouteOn())) then
    hideAll()
    return
  end

  local yards = MINIMAP_YARDS[IsIndoors() and "indoor" or "outdoor"][Minimap:GetZoom()] or 466
  local radius = yards / 2
  local halfW, halfH = Minimap:GetWidth() / 2, Minimap:GetHeight() / 2
  local square = GetMinimapShape and GetMinimapShape() == "SQUARE"
  local facing = GetCVar("rotateMinimap") == "1" and GetPlayerFacing and GetPlayerFacing()
  local cos, sin = math.cos(facing or 0), math.sin(facing or 0)

  -- world (yards) -> minimap offset in radii, and its distance from the centre (1 = edge)
  local function project(x, y)
    local ex, ny = (py - y) / radius, (x - px) / radius
    if facing then ex, ny = ex * cos + ny * sin, ny * cos - ex * sin end
    local d = square and math.max(math.abs(ex), math.abs(ny)) or sqrt(ex * ex + ny * ny)
    return ex, ny, d
  end

  local target = ns.Target()

  -- dotted loop --------------------------------------------------------
  if db.minimapRoute and ns.RouteOn() then
    local tour = ns.Tour()
    local n = #tour
    local gap = radius / 9                       -- yards between dots
    local offset = (clock * gap * 1.2) % gap     -- flowing forward
    local size = 4
    local step = db.reverse and -1 or 1
    local start = 1
    for i, s in ipairs(tour) do if s == target then start = i end end
    local reach = radius * 1.05

    -- you -> next spot, brighter
    local function trail(ax, ay, bx, by, r, g, b, a, sz)
      local dx, dy = bx - ax, by - ay
      local len = sqrt(dx * dx + dy * dy)
      if len < 1 then return end
      -- skip legs that never come near the minimap
      local t = math.max(0, math.min(1, ((px - ax) * dx + (py - ay) * dy) / (len * len)))
      local cx, cy = ax + dx * t - px, ay + dy * t - py
      if cx * cx + cy * cy > reach * reach then return end
      local dist = offset
      while dist < len and nDots < MAX_DOTS do
        local f = dist / len
        local ex, ny, d = project(ax + dx * f, ay + dy * f)
        if d <= 0.94 then
          local tex = dot()
          tex:SetSize(sz, sz)
          tex:SetVertexColor(r, g, b, a)
          tex:ClearAllPoints()
          tex:SetPoint("CENTER", Minimap, "CENTER", ex * halfW, ny * halfH)
          tex:Show()
        end
        dist = dist + gap
      end
    end

    -- (legs go around mountains through their waypoints)
    if target and target.cont == cont then
      local _, via = ns.PathFromPlayer(target, cont, px, py)
      local fx, fy = px, py
      for k = 1, #via + 1 do
        local to = via[k] or target
        trail(fx, fy, to.x, to.y, 1, 0.82, 0.35, 0.95, size + 1.5)
        fx, fy = to.x, to.y
      end
    end
    for k = 0, n - 1 do
      local a = tour[((start - 1 + k * step) % n) + 1]
      local b = tour[((start - 1 + (k + 1) * step) % n) + 1]
      if a.cont == cont and b.cont == cont then
        local near = k < 3
        local from = a
        local via = ns.Leg(a, b)
        for j = 1, #via + 1 do
          local to = via[j] or b
          trail(from.x, from.y, to.x, to.y, 1, near and 0.5 or 0.32, near and 0.2 or 0.14, near and 0.85 or 0.5, size)
          from = to
        end
      end
    end
  end

  -- spot icons ---------------------------------------------------------
  local size = db.minimapPinSize or 12
  for _, s in ipairs(ns.Spots()) do
    if s.cont == cont then
      local isTarget = s == target
      if db.minimapPins or isTarget then
        local ex, ny, d = project(s.x, s.y)
        if d <= 1 or isTarget then
          nPins = nPins + 1
          local p = pins[nPins] or createPin()
          pins[nPins] = p
          p.spot = s
          p.dist = math.floor(sqrt((s.x - px) ^ 2 + (s.y - py) ^ 2))
          if d > 1 then ex, ny = ex / d, ny / d end -- the next spot stays on the edge
          local checked = ns.IsChecked(s)
          local sz = isTarget and size * 1.35 or size
          p:SetSize(sz, sz)
          p.glow:SetSize(sz * 2.4, sz * 2.4)
          p.glow:SetShown(isTarget)
          if isTarget then p.glow:SetAlpha(0.55 + 0.45 * math.sin(clock * 5)) end
          p.tex:SetDesaturated(checked and true or false)
          p:SetAlpha(checked and 0.35 or ((d > 1) and 0.85 or 1))
          p:SetFrameLevel(layer:GetFrameLevel() + (isTarget and 10 or 2))
          p:ClearAllPoints()
          p:SetPoint("CENTER", Minimap, "CENTER", ex * halfW, ny * halfH)
          p:Show()
        end
      end
    end
  end

  for i = nPins + 1, #pins do pins[i]:Hide() end
  for i = nDots + 1, #dots do dots[i]:Hide() end
end

function ns.InitMinimap()
  layer = CreateFrame("Frame", nil, Minimap)
  layer:SetAllPoints(Minimap)
  layer:SetFrameLevel(Minimap:GetFrameLevel() + 5)
  local elapsed = 0
  layer:SetScript("OnUpdate", function(_, e)
    clock = clock + e
    elapsed = elapsed + e
    if elapsed < (ns.RouteOn() and UPDATE_EVERY or IDLE_EVERY) then return end
    elapsed = 0
    ns.RefreshMinimap()
  end)
end
