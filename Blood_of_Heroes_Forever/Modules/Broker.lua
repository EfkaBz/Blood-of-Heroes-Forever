-- Blood of Heroes (Forever): DataBroker launcher, minimap button (LibDBIcon: the standard gold
-- ring), entry in the game's AddOns settings, slash commands
local _, ns = ...
local L = ns.L
local S = ns.Skin

local NAME = "Blood of Heroes (Forever)"
local obj, icon

function ns.RefreshBroker()
  if obj then obj.text = ns.RouteOn() and L["Route on"] or ("%d"):format(ns.Session.looted) end
end

function ns.UpdateMinimapButton()
  if not icon then return end
  ns.db.minimapIcon.hide = ns.db.hideMinimap and true or nil
  if ns.db.hideMinimap then icon:Hide(NAME) else icon:Show(NAME) end
end

function ns.InitBroker()
  local ldb = LibStub and LibStub("LibDataBroker-1.1", true)
  if not ldb then return end
  obj = ldb:NewDataObject(NAME, {
    type = "data source",
    label = "Blood of Heroes",
    icon = ns.ADDON_ICON,
    OnClick = function(_, button)
      if button == "RightButton" then ns.ToggleRoute() else ns.ToggleWindow() end
    end,
    OnTooltipShow = function(tt)
      tt:AddLine("Blood of Heroes (Forever)", 1, 0.55, 0.25)
      local s = ns.Target()
      if s then
        local d = ns.DistanceTo(s)
        local i, n = ns.Progress()
        tt:AddDoubleLine(L["Spot %d/%d"]:format(i, n), d and L["%d yd"]:format(d) or "", 1, 1, 1, 1, 0.82, 0)
      end
      tt:AddLine(L["Session: |cffffa040%d|r looted   %.1f/h   %s"]:format(ns.Session.looted, ns.LootRate(),
        ns.FormatTime(ns.SessionTime())), 1, 1, 1)
      tt:AddLine(" ")
      tt:AddLine(L["Left-click: open the window"], 0.5, 1, 0.5)
      tt:AddLine(ns.db.routeOn and L["Right-click: stop the route"] or L["Right-click: start the route"], 0.5, 1, 0.5)
    end,
  })
  ns.RefreshBroker()

  icon = LibStub("LibDBIcon-1.0", true)
  if icon then
    ns.db.minimapIcon.hide = ns.db.hideMinimap and true or nil
    icon:Register(NAME, obj, ns.db.minimapIcon)
    if icon.AddButtonToCompartment and icon.IsButtonCompartmentAvailable and icon:IsButtonCompartmentAvailable() then
      icon:AddButtonToCompartment(NAME)
    end
  end
end

-- Game settings > AddOns: a page with a button that opens the window -------------
function ns.InitSettingsPanel()
  if not (Settings and Settings.RegisterCanvasLayoutCategory) then return end
  local panel = CreateFrame("Frame")
  panel.name = "Blood of Heroes"
  local title = S.Text(panel, 18, "gold")
  title:SetPoint("TOPLEFT", 16, -16)
  title:SetText("Blood of Heroes (Forever)  |cffa6857b" .. ns.VERSION .. "|r")
  local open = S.Button(panel, L["Open the window"], 200, 28, function()
    if SettingsPanel and SettingsPanel:IsShown() and not InCombatLockdown() then HideUIPanel(SettingsPanel) end
    ns.ToggleWindow(true)
  end, true)
  open:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -16)
  local help = S.Text(panel, 12, "muted")
  help:SetPoint("TOPLEFT", open, "BOTTOMLEFT", 0, -12)
  help:SetText("/boh")
  local category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
  Settings.RegisterAddOnCategory(category)
end

-- Slash commands -------------------------------------------------------------
SLASH_BLOODOFHEROESFOREVER1 = "/boh"
SlashCmdList.BLOODOFHEROESFOREVER = function(msg)
  msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  local size = msg:match("^size%s+(%d+)$")
  if size then
    ns.db.pinSize = tonumber(size)
    ns.db.pinSize = ns.PinSize()
    ns.Print(L["icon size = %d"]:format(ns.db.pinSize))
    ns.Refresh()
  elseif msg == "route" or msg == "start" then
    if not ns.db.routeOn then ns.StartRoute() end
  elseif msg == "stop" then
    ns.StopRoute()
  elseif msg == "skip" then
    ns.SkipTarget()
  elseif msg == "reverse" then
    ns.ReverseRoute()
  elseif msg == "nearest" then
    ns.NearestTarget()
  elseif msg == "both" or msg == "zone" then
    ns.SetScope(msg)
  elseif msg == "reset" then
    ns.ResetChecked()
  elseif msg == "on" or msg == "show" then
    ns.db.pins = true; ns.Refresh()
  elseif msg == "off" or msg == "hide" then
    ns.db.pins = false; ns.Refresh()
  elseif msg == "help" then
    ns.Print("/boh - " .. L["open the window"])
    ns.Print("/boh route | stop | skip | reverse | nearest | zone | both | reset | on | off | size N")
  else
    ns.ToggleWindow()
  end
end
