-- Blood of Heroes (Forever): main window (route, display settings, statistics)
local ADDON, ns = ...
local L = ns.L
local S = ns.Skin

-- two columns side by side (wide rather than tall: fits a 1080p screen)
local COL = 340
local GAP = 24
local PAD = 16
local WIDTH = 2 * COL + GAP + 2 * PAD
local INNER = WIDTH - 2 * PAD

local frame
local sections = {}
local controls = {}

-- Theme (reloads the UI: the windows are built at load) ------------------------
StaticPopupDialogs.BLOODOFHEROESFOREVER_RELOAD = {
  text = "",
  button1 = OKAY, button2 = CANCEL,
  OnAccept = function(_, save) save(); ReloadUI() end,
  timeout = 0, whileDead = true, hideOnEscape = true,
}

local function themeSelector(parent)
  local options = {
    { "default", L["Default"], L["Default"] .. " (Blood of Heroes)" },
    { "forever", "Forever", "Forever (" .. L["game interface"] .. ")" },
  }
  return S.Dropdown(parent, options, 78, 210, function() return ns.db.theme or "forever" end, function(value)
    if (ns.db.theme or "forever") ~= value then
      StaticPopupDialogs.BLOODOFHEROESFOREVER_RELOAD.text = L["The interface will be reloaded to apply the theme."]
      local d = StaticPopup_Show("BLOODOFHEROESFOREVER_RELOAD")
      if d then d.data = function() ns.db.theme = value end end
    end
  end, L["Theme"])
end

local function languageSelector(parent)
  local options = {
    { "auto", L["Auto"], L["Auto (game language)"] },
    { "enUS", "EN", "English" },
    { "frFR", "FR", "Français" },
  }
  return S.Dropdown(parent, options, 52, 170, function() return ns.db.lang or "auto" end, function(value)
    if (ns.db.lang or "auto") ~= value then
      StaticPopupDialogs.BLOODOFHEROESFOREVER_RELOAD.text = L["The interface will be reloaded to apply the language."]
      local d = StaticPopup_Show("BLOODOFHEROESFOREVER_RELOAD")
      if d then d.data = function() ns.db.lang = value end end
    end
  end, L["Language"])
end

-- Layout -------------------------------------------------------------------
local HEADER_TOP = 46

local function relayout()
  if not frame then return end
  local cols = { 0, 0 }
  for _, sec in ipairs(sections) do
    cols[sec.col] = cols[sec.col] + 22 + 6 + sec.height * sec.p + 10
  end
  frame:SetHeight(HEADER_TOP + frame.shift + frame.topBlock + math.max(cols[1], cols[2]) + 8)
end

local function addSection(col, key, title, height, build)
  local prev
  for _, sec in ipairs(sections) do
    if sec.col == col then prev = sec end
  end
  local header = S.Section(frame.content, title)
  if prev then
    header:SetPoint("TOPLEFT", prev.body, "BOTTOMLEFT", 0, -10)
  else
    header:SetPoint("TOPLEFT", frame.content, "TOPLEFT", (col - 1) * (COL + GAP), -frame.topBlock)
  end
  header:SetWidth(COL)
  local body = CreateFrame("Frame", nil, frame.content)
  body:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -6)
  body:SetSize(COL, height)
  if body.SetClipsChildren then pcall(body.SetClipsChildren, body, true) end
  build(body)
  local sec = { col = col, header = header, body = body, height = height, p = 1 }
  sections[#sections + 1] = sec
  S.Foldable(header,
    function() return not ns.db.sections[key] end,
    function(open) ns.db.sections[key] = (not open) or nil end,
    function(p)
      sec.p = p
      body:SetHeight(math.max(0.01, height * p))
      body:SetAlpha(p)
      body:SetShown(p > 0.01)
      relayout()
    end)
  return sec
end

-- Controls -----------------------------------------------------------------
local function tip(widget, text)
  widget:HookScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(text, 1, 1, 1, true)
    GameTooltip:Show()
  end)
  widget:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

local function check(body, y, label, key, invert, help, after)
  local c = S.Check(body, label, 16)
  c:SetPoint("TOPLEFT", 4, -y)
  c:FitLabel(COL - 40)
  c:SetScript("OnClick", function(self)
    local on = self:GetChecked() and true or false
    if invert then on = not on end
    ns.db[key] = on
    if after then after(on) end
    ns.Refresh()
  end)
  c.refresh = function() c:SetChecked((ns.db[key] and true or false) ~= (invert and true or false)) end
  if help then tip(c, help) end
  controls[#controls + 1] = c
  return c
end

local function slider(body, y, label, min, max, key, after, x, width)
  local s = S.Slider(body, width or (COL - 12), min, max, label, function(v)
    if ns.db[key] ~= v then
      ns.db[key] = v
      if after then after(v) end
      ns.Refresh()
    end
  end)
  s:SetPoint("TOPLEFT", x or 6, -(y + 18))
  s.refresh = function()
    s:SetValue(ns.db[key])
    s.value:SetText(ns.db[key]) -- (a value of 0 may not fire OnValueChanged on a new slider)
  end
  controls[#controls + 1] = s
  return s
end

local function stat(body, y)
  local fs = S.Text(body, 12, "text")
  fs:SetPoint("TOPLEFT", 4, -y)
  fs:SetWidth(COL - 8)
  fs:SetWordWrap(false)
  return fs
end

-- Refresh ------------------------------------------------------------------
local function refreshStats()
  local sess = ns.Session
  frame.sSession:SetText(L["Session: |cffffa040%d|r looted   %.1f/h   %s"]:format(sess.looted, ns.LootRate(), ns.FormatTime(ns.SessionTime())))
  frame.sChecked:SetText(L["Spots checked this session: |cffffa040%d|r"]:format(sess.checked))
  local st = ns.db.stats
  frame.sTotal:SetText(L["Total looted: |cffffa040%d|r   (%s %d, %s %d)"]:format(st.total or 0,
    L["West"], st[ns.WPL] or 0, L["East"], st[ns.EPL] or 0))
  -- best spots
  local best = {}
  for _, s in ipairs(ns.Spots()) do
    local n = ns.db.loots[s.key]
    if n then best[#best + 1] = { s = s, n = n } end
  end
  table.sort(best, function(a, b) return a.n > b.n end)
  for i = 1, 3 do
    local e = best[i]
    frame.sBest[i]:SetText(e and ("|cffa6857b%d.|r %s (%.1f, %.1f)  |cffffa040x%d|r"):format(i, ns.ZoneName(e.s.zone), e.s.mx, e.s.my, e.n)
      or (i == 1 and ("|cffa6857b" .. L["No Blood of Heroes looted yet."] .. "|r") or ""))
  end
end

local function routeSummary()
  local zone = ns.PlayerMap()
  local key = ns.RouteOn() and ns.TourKey() or (ns.db.scope == "both" and "both" or (ns.ZoneGroup(zone) or ns.WPL))
  local tour = ns.GetTour(key)
  local where = key == "both" and L["Both Plaguelands"] or ns.ZoneName(key)
  return L["%s: %d spots, %d yards per lap"]:format(where, #tour, ns.TourLength(key))
end

function ns.RefreshWindow()
  if not frame or not frame:IsShown() then return end
  for _, c in ipairs(controls) do c.refresh() end
  frame.start:SetText(ns.db.routeOn and L["Stop the route"] or L["Start the route"])
  frame.summary:SetText(routeSummary())
  frame.scope.Refresh()
  refreshStats()
end

-- Window -------------------------------------------------------------------
local function create()
  local f = S.Window("BloodOfHeroesForeverWindow", UIParent, WIDTH, 600, "Blood of Heroes")
  frame = f
  f:SetFrameStrata("HIGH")
  f:SetPoint("CENTER")
  S.Draggable(f, f.titleBar)
  tinsert(UISpecialFrames, f:GetName())

  -- title + version
  if S.FOREVER then
    f.title:SetText("Blood of Heroes  |cffffffff" .. ns.VERSION .. "|r")
  else
    local v = S.Text(f.titleBar, 11, "muted")
    v:SetPoint("LEFT", f.title, "RIGHT", 8, -1)
    v:SetText(ns.VERSION)
  end
  local theme = themeSelector(f.titleBar)
  theme:SetPoint("RIGHT", f.corner, "LEFT", -8, 0)
  local lang = languageSelector(f.titleBar)
  lang:SetPoint("RIGHT", theme, "LEFT", -6, 0)
  ns.BugButton(f.titleBar):SetPoint("RIGHT", lang, "LEFT", -6, 0)

  local content = CreateFrame("Frame", nil, f)
  content:SetPoint("TOPLEFT", PAD, -(HEADER_TOP + f.shift))
  content:SetPoint("TOPRIGHT", -PAD, -(HEADER_TOP + f.shift))
  content:SetHeight(1)
  f.content = content

  -- start / stop + summary
  f.start = S.Button(content, "", INNER, 30, function() ns.ToggleRoute() end, true)
  f.start:SetPoint("TOPLEFT")
  f.summary = S.Text(content, 11, "muted")
  f.summary:SetPoint("TOP", f.start, "BOTTOM", 0, -6)
  f.summary:SetWidth(INNER)
  f.summary:SetJustifyH("CENTER")
  f.topBlock = 30 + 6 + 14 + 14

  -- Route ------------------------------------------------------------------
  addSection(1, "route", L["Route"], 196, function(b)
    local lbl = S.Text(b, 12, "text")
    lbl:SetPoint("TOPLEFT", 4, -6)
    lbl:SetText(L["Loop"])
    f.scope = S.Dropdown(b, {
      { "zone", L["Current zone"], L["The Plaguelands you are in"] },
      { "both", L["Both zones"], L["Both Plaguelands in one loop"] },
    }, 150, 220, function() return ns.db.scope end, function(v) ns.SetScope(v) end)
    f.scope:SetPoint("TOPRIGHT", -2, -2)

    check(b, 34, L["Walk the loop the other way round"], "reverse", false, nil, function(on) ns.SetReverse(on) end)
    local r = slider(b, 62, L["Check radius (yards)"], 10, 80, "radius")
    tip(r, L["A spot counts as checked once you get this close to it."])
    local c = slider(b, 108, L["Checked spots skipped for (minutes)"], 1, 30, "cooldown")
    tip(c, L["Checked spots are greyed out and skipped by the loop for this long."])
    local reset = S.Button(b, L["Reset checked spots"], 170, 22, function() ns.ResetChecked() end)
    reset:SetPoint("TOPLEFT", 4, -162)
  end)

  -- Display ---------------------------------------------------------------
  addSection(2, "display", L["Display"], 284, function(b)
    check(b, 4, L["Spawn icons on the world map"], "pins")
    check(b, 30, L["Spawn icons on the minimap"], "minimapPins")
    -- both icon sizes side by side
    local half = (COL - 12 - 20) / 2
    slider(b, 56, L["World map icon size"], ns.MIN_PIN_SIZE, ns.MAX_PIN_SIZE, "pinSize", nil, 6, half)
    slider(b, 56, L["Minimap icon size"], ns.MIN_PIN_SIZE, ns.MAX_PIN_SIZE, "minimapPinSize", nil, 6 + half + 20, half)
    check(b, 108, L["Route lines on the world map"], "mapRoute")
    check(b, 134, L["Route on the minimap"], "minimapRoute")
    check(b, 160, L["Navigation arrow window"], "tracker")
    -- opacity of that window, side by side
    local help = L["Navigation window. With both at 0, only its content stays visible (texts, icon, arrow, buttons)."]
    local bg = slider(b, 186, L["Background opacity (%)"], 0, 100, "trackerBg", nil, 6, half)
    local border = slider(b, 186, L["Border opacity (%)"], 0, 100, "trackerBorder", nil, 6 + half + 20, half)
    for _, s in ipairs({ bg, border }) do
      s:SetValueStep(5)
      tip(s, help)
    end
    check(b, 238, L["Sounds"], "sound")
    check(b, 264, L["Minimap button"], "hideMinimap", true, nil, function() ns.UpdateMinimapButton() end)
  end)

  -- Statistics (under the route, left column) -------------------------------
  addSection(1, "stats", L["Statistics"], 150, function(b)
    f.sSession = stat(b, 4)
    f.sChecked = stat(b, 24)
    f.sTotal = stat(b, 44)
    local hdr = S.Text(b, 12, "gold")
    hdr:SetPoint("TOPLEFT", 4, -70)
    hdr:SetText(L["Best spots"])
    f.sBest = { stat(b, 88), stat(b, 104), stat(b, 120) }
    local reset = S.Button(b, L["Reset"], 70, 20, function() ns.ResetStats() end)
    reset:SetPoint("TOPRIGHT", -2, -66)
  end)

  relayout()

  local elapsed = 0
  f:SetScript("OnUpdate", function(_, e)
    elapsed = elapsed + e
    if elapsed < 1 then return end
    elapsed = 0
    refreshStats()
  end)
  f:HookScript("OnShow", ns.RefreshWindow)
  f:Hide()
  return f
end

function ns.ToggleWindow(show)
  frame = frame or create()
  if show == nil then show = not frame:IsShown() end
  if show then
    frame:Show()
    ns.RefreshWindow()
  else
    S.Close(frame)
  end
end
