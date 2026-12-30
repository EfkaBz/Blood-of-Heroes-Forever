-- Blood of Heroes (Forever): navigation window while the loop runs
-- next spot, distance, an arrow that turns toward it (green when you face it), lap progress,
-- session stats and the route buttons
local _, ns = ...
local L = ns.L
local S = ns.Skin

local tracker
local pi = math.pi

local function fmtTime(sec)
  sec = math.floor(sec)
  local h, m, s = math.floor(sec / 3600), math.floor(sec / 60) % 60, sec % 60
  if h > 0 then return ("%d:%02d:%02d"):format(h, m, s) end
  return ("%d:%02d"):format(m, s)
end
ns.FormatTime = fmtTime

local function normAngle(a)
  a = a % (2 * pi)
  if a > pi then a = a - 2 * pi end
  return a
end

local function update(f, elapsed)
  local s = ns.Target()
  if not s then return end
  local i, n, laps = ns.Progress()
  f.name:SetText(L["Spot %d/%d"]:format(i, n) .. (laps > 0 and ("  |cffa6857b" .. L["lap %d"]:format(laps + 1) .. "|r") or ""))
  f.where:SetText(("%s  |cffa6857b(%.1f, %.1f)|r"):format(ns.ZoneName(s.zone), s.mx, s.my))
  f.bar:SetMinMaxValues(0, n)
  if f.barValue ~= i - 1 then f.barValue = i - 1; f.bar:SetValue(i - 1) end

  local sess = ns.Session
  f.stats:SetText(L["Looted: %d   %.1f/h   %s"]:format(sess.looted, ns.LootRate(), fmtTime(ns.SessionTime())))

  local cont, px, py = ns.PlayerWorldPos()
  if cont and cont == s.cont then
    -- walking distance; the arrow aims at the next waypoint around the mountains
    local d, via = ns.PathFromPlayer(s, cont, px, py)
    local aim = via[1] or s
    local dx, dy = aim.x - px, aim.y - py
    f.dist:SetText(L["%d yd"]:format(d))
    local facing = GetPlayerFacing and GetPlayerFacing()
    if facing then
      local want = normAngle(math.atan2(dy, dx) - facing)
      -- eased turn along the shortest way
      f.angle = f.angle + normAngle(want - f.angle) * math.min(1, elapsed * 12)
      f.arrow:SetRotation(f.angle)
      local off = math.abs(normAngle(want)) / pi -- 0 = straight ahead, 1 = behind
      f.arrow:SetVertexColor(0.35 + 0.65 * off, 1 - 0.7 * off, 0.3 - 0.15 * off)
      f.arrowGlow:SetVertexColor(0.35 + 0.65 * off, 1 - 0.7 * off, 0.3 - 0.15 * off, 0.5)
      -- arriving: the arrow beats
      local close = d < (ns.db.radius or 35) * 2.5
      local scale = close and (1 + 0.12 * math.sin(GetTime() * 9)) or 1
      f.arrow:SetSize(38 * scale, 38 * scale)
      f.arrow:Show(); f.arrowGlow:Show()
    else
      f.arrow:Hide(); f.arrowGlow:Hide()
    end
  else
    f.dist:SetText(L["far away"])
    f.arrow:Hide(); f.arrowGlow:Hide()
  end
end

local function button(parent, text, width, onClick, tip)
  local b = S.Button(parent, text, width, 20, onClick)
  if tip then
    b:HookScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
      GameTooltip:AddLine(tip, 1, 1, 1, true)
      GameTooltip:Show()
    end)
    b:HookScript("OnLeave", function() GameTooltip:Hide() end)
  end
  return b
end

local function create()
  local f = CreateFrame("Frame", "BloodOfHeroesForeverTracker", UIParent)
  f:SetSize(300, 122)
  f:SetFrameStrata("MEDIUM")
  local edge = S.FadingPanel(f, 12)
  f:SetClampedToScreen(true)
  S.Draggable(f, f, function(self)
    local p, _, rp, x, y = self:GetPoint()
    ns.db.trackerPos = { p, rp, x, y }
  end)
  local pos = ns.db.trackerPos
  if pos then f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else f:SetPoint("TOP", 0, -140) end
  f.angle = 0

  -- accent strip on the left edge (fades with the border)
  local strip = edge:CreateTexture(nil, "ARTWORK")
  strip:SetPoint("TOPLEFT", 1, -12)
  strip:SetPoint("BOTTOMLEFT", 1, 12)
  strip:SetWidth(2)
  strip:SetColorTexture(S.Color(S.C.accent))
  strip:SetShown(not S.FOREVER)

  local icon = S.Icon(f, 34)
  icon:SetPoint("TOPLEFT", 14, -12)
  icon.tex:SetTexture(ns.PIN_ICON)
  f.flash = icon:CreateTexture(nil, "OVERLAY", nil, 2)
  f.flash:SetTexture(ns.MEDIA .. "Glow")
  f.flash:SetBlendMode("ADD")
  f.flash:SetPoint("CENTER")
  f.flash:SetSize(80, 80)
  f.flash:SetVertexColor(1, 0.6, 0.2)
  f.flash:SetAlpha(0)

  f.plus = S.Text(f, 14, "gold")
  f.plus:SetPoint("CENTER", icon, "CENTER")
  f.plus:SetAlpha(0)

  f.arrowGlow = f:CreateTexture(nil, "ARTWORK")
  f.arrowGlow:SetTexture(ns.MEDIA .. "Glow")
  f.arrowGlow:SetBlendMode("ADD")
  f.arrowGlow:SetSize(60, 60)
  f.arrowGlow:SetPoint("TOPRIGHT", -2, 2)
  f.arrow = f:CreateTexture(nil, "OVERLAY")
  f.arrow:SetTexture(ns.MEDIA .. "Arrow")
  f.arrow:SetSize(38, 38)
  f.arrow:SetPoint("CENTER", f.arrowGlow, "CENTER")

  f.name = S.Text(f, 13, "gold")
  f.name:SetPoint("TOPLEFT", icon, "TOPRIGHT", 9, -1)
  f.name:SetPoint("RIGHT", f.arrowGlow, "LEFT", 4, 0)
  f.name:SetWordWrap(false)

  f.where = S.Text(f, 11, "text")
  f.where:SetPoint("TOPLEFT", f.name, "BOTTOMLEFT", 0, -4)
  f.where:SetPoint("RIGHT", f.arrowGlow, "LEFT", 4, 0)
  f.where:SetWordWrap(false)

  f.dist = S.Text(f, 12, "gold")
  f.dist:SetPoint("TOP", f.arrowGlow, "BOTTOM", 0, 8)
  f.dist:SetJustifyH("CENTER")

  f.bar = S.ProgressBar(f, 6)
  f.bar:SetPoint("TOPLEFT", icon, "BOTTOMLEFT", 0, -8)
  f.bar:SetPoint("RIGHT", f, "RIGHT", -70, 0)

  f.stats = S.Text(f, 11, "muted")
  f.stats:SetPoint("TOPLEFT", f.bar, "BOTTOMLEFT", 0, -5)

  local skip = button(f, L["Skip"], 62, function() ns.SkipTarget() end, L["Mark this spot as checked and go to the next one"])
  skip:SetPoint("BOTTOMLEFT", 14, 11)
  local rev = button(f, L["Reverse"], 62, function() ns.ReverseRoute() end, L["Walk the loop the other way round"])
  rev:SetPoint("LEFT", skip, "RIGHT", 4, 0)
  local near = button(f, L["Nearest"], 62, function() ns.NearestTarget() end, L["Restart the loop from the nearest spot"])
  near:SetPoint("LEFT", rev, "RIGHT", 4, 0)
  local close = S.CloseButton(f, function() ns.StopRoute() end)
  close:SetPoint("BOTTOMRIGHT", -10, 10)
  close:HookScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine(L["Stop the route"], 1, 1, 1)
    GameTooltip:Show()
  end)
  close:HookScript("OnLeave", function() GameTooltip:Hide() end)

  local elapsed = 0
  f:SetScript("OnUpdate", function(self, e)
    elapsed = elapsed + e
    if elapsed < 0.03 then return end
    update(self, elapsed)
    elapsed = 0
  end)
  f:Hide()
  return f
end

function ns.RefreshTracker()
  local want = ns.RouteOn() and ns.db.tracker
  if not want then
    if tracker and tracker:IsShown() and not tracker.closing then
      tracker.closing = true -- (cleared when the animation hides it)
      S.AnimateClose(tracker, 0, 10)
    end
    return
  end
  tracker = tracker or create()
  tracker:SetPanelAlpha(ns.db.trackerBg / 100, ns.db.trackerBorder / 100)
  -- (restarted while it was closing: opening again replaces the closing animation)
  if not tracker:IsShown() or tracker.closing then
    tracker.closing = nil
    tracker:Show()
    S.AnimateOpen(tracker, 0, 10)
  end
  update(tracker, 0)
end

-- Blood of Heroes looted: a flash on the icon and a "+1" rising from it
function ns.FlashTracker()
  if not (tracker and tracker:IsShown()) then return end
  tracker.flash:SetAlpha(1)
  S.FadeTo(tracker.flash, 0, 1.2)
  tracker.plus:SetText("+1")
  S.Tween(tracker.plus, { dur = 1.4, from = 0, to = 1, set = function(v)
    tracker.plus:SetPoint("CENTER", tracker.plus:GetParent(), "TOPLEFT", 31, -29 + 26 * v)
    tracker.plus:SetAlpha(1 - v)
  end })
end
