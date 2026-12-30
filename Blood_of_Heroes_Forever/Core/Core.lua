-- Blood of Heroes (Forever): constants, saved state, world positions, startup
local ADDON, ns = ...
local L = ns.L

local GetMetadata = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
ns.VERSION = GetMetadata and GetMetadata(ADDON, "Version") or ""
ns.ADDON_ICON = "Interface\\AddOns\\" .. ADDON .. "\\Media\\icon.png"
ns.PIN_ICON = "Interface\\AddOns\\" .. ADDON .. "\\Media\\icon.png"
ns.MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\UI\\"
ns.PREFIX = "|cffff6a3dBlood of Heroes|r: "

ns.WPL, ns.EPL = 1422, 1423
ns.ZONES = { [1422] = true, [1423] = true }
-- Tirisfal Glades has 3 spawns by the Bulwark: they belong to the Western Plaguelands loop
ns.MAPS = { [1420] = true, [1422] = true, [1423] = true } -- maps that show spawns
local GROUP = { [1420] = 1422, [1422] = 1422, [1423] = 1423 }
function ns.ZoneGroup(mapID) return mapID and GROUP[mapID] end

ns.DEFAULT_PIN_SIZE, ns.MIN_PIN_SIZE, ns.MAX_PIN_SIZE = 10, 4, 24

local DEFAULTS = {
  pins = true,          -- spawn icons on the world map
  pinSize = 10,
  mapRoute = true,      -- route lines on the world map
  minimapRoute = true,  -- dotted route on the minimap
  minimapPins = true,   -- spawn icons on the minimap
  minimapPinSize = 12,
  tracker = true,       -- navigation arrow window while the route runs
  trackerBg = 100,      -- opacity (%) of that window's background...
  trackerBorder = 100,  -- ...and of its border (both 0: only the content shows)
  sound = true,         -- sound when a spot is reached / a Blood of Heroes is looted
  scope = "zone",       -- "zone": the Plaguelands you are in, "both": both zones in one loop
  reverse = false,      -- walk the loop the other way round
  radius = 35,          -- yards: a spot counts as checked once you are this close
  cooldown = 5,         -- minutes a checked spot stays greyed out and skipped
  routeOn = false,
  hideMinimap = false,
}

-- Saved state ------------------------------------------------------------
local function initDB()
  BloodOfHeroesForeverDB = BloodOfHeroesForeverDB or {}
  local db = BloodOfHeroesForeverDB
  for k, v in pairs(DEFAULTS) do
    if db[k] == nil then db[k] = v end
  end
  db.checked = db.checked or {}   -- spot key -> time() it was checked
  db.loots = db.loots or {}       -- spot key -> Blood of Heroes looted there
  db.stats = db.stats or { total = 0 }
  db.sections = db.sections or {}
  db.minimapIcon = db.minimapIcon or {}

  -- settings of version 1.x
  if BloodOfHeroesForeverEnabled == false then db.pins = false end
  if tonumber(BloodOfHeroesForeverPinSize) then db.pinSize = tonumber(BloodOfHeroesForeverPinSize) end
  BloodOfHeroesForeverEnabled, BloodOfHeroesForeverPinSize = nil, nil

  ns.db = db
end

function ns.PinSize()
  local s = tonumber(ns.db.pinSize) or ns.DEFAULT_PIN_SIZE
  return math.max(ns.MIN_PIN_SIZE, math.min(ns.MAX_PIN_SIZE, s))
end

-- Safe event registration (an unknown event raises an error on this client)
function ns.RegisterEvents(frame, ...)
  for i = 1, select("#", ...) do
    pcall(frame.RegisterEvent, frame, (select(i, ...)))
  end
end

-- World positions --------------------------------------------------------
-- continent ID and position in yards (x = north, y = west) of a map position (0-1)
function ns.WorldPos(mapID, x, y)
  if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return end
  local ok, cont, pos = pcall(C_Map.GetWorldPosFromMapPos, mapID, CreateVector2D(x, y))
  if ok and cont and pos then return cont, pos.x, pos.y end
end

-- map position (0-1) of a world position on a given map, or nil
function ns.MapPosFromWorld(cont, x, y, mapID)
  if not (C_Map and C_Map.GetMapPosFromWorldPos and CreateVector2D) then return end
  local ok, _, pos = pcall(C_Map.GetMapPosFromWorldPos, cont, CreateVector2D(x, y), mapID)
  if ok and pos then return pos.x, pos.y end
end

function ns.PlayerMap()
  return C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
end

-- continent, x, y (yards) of the player, or nil (instances, loading screens)
function ns.PlayerWorldPos()
  local mapID = ns.PlayerMap()
  local p = mapID and C_Map.GetPlayerMapPosition(mapID, "player")
  if p then
    local x, y = p:GetXY()
    if x and (x ~= 0 or y ~= 0) then return ns.WorldPos(mapID, x, y) end
  end
end

function ns.ZoneName(mapID)
  local own = ns.LocalZoneName and ns.LocalZoneName(mapID)
  if own then return own end
  local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
  return info and info.name or tostring(mapID)
end

function ns.Print(msg) print(ns.PREFIX .. msg) end

function ns.PlaySound(kit)
  if ns.db.sound and SOUNDKIT and SOUNDKIT[kit] then PlaySound(SOUNDKIT[kit], "Master") end
end

-- Refresh everything that shows the route / settings
function ns.Refresh()
  if not ns.db then return end
  if ns.RefreshMap then ns.RefreshMap(true) end
  if ns.RefreshMinimap then ns.RefreshMinimap() end
  if ns.RefreshTracker then ns.RefreshTracker() end
  if ns.RefreshWindow then ns.RefreshWindow() end
  if ns.RefreshBroker then ns.RefreshBroker() end
end

-- Startup ----------------------------------------------------------------
local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function(_, event, arg1)
  if event == "ADDON_LOADED" and arg1 == ADDON then
    initDB()
    ns.SetLanguage(ns.db.lang or "auto")
    -- Forever (the game's interface) by default; before any window is built (changing it reloads the UI)
    ns.Skin.ApplyTheme(ns.db.theme or "forever")
  elseif event == "PLAYER_LOGIN" then
    ns.InitRoute()
    ns.InitWorldMap()
    ns.InitMinimap()
    ns.InitBroker()
    ns.InitSettingsPanel()
    ns.InitVersion()
  end
end)
