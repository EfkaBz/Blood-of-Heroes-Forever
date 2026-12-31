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
local function closeGameSettings()
  if InCombatLockdown() then return end
  if SettingsPanel and SettingsPanel:IsShown() then HideUIPanel(SettingsPanel) end
  if InterfaceOptionsFrame and InterfaceOptionsFrame:IsShown() then HideUIPanel(InterfaceOptionsFrame) end
  if GameMenuFrame and GameMenuFrame:IsShown() then HideUIPanel(GameMenuFrame) end
end

local function buildSettingsPanel(panel)
  local logo = S.Icon(panel, 40)
  logo:SetPoint("TOPLEFT", 16, -16)
  logo.tex:SetTexture(ns.ADDON_ICON)
  logo.tex:SetTexCoord(0, 1, 0, 1)
  local title = S.Text(panel, 18, "gold")
  title:SetPoint("LEFT", logo, "RIGHT", 12, 4)
  title:SetText(NAME)
  local version = S.Text(panel, 12, "muted")
  version:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -3)
  version:SetText("v" .. ns.VERSION)

  local hint = S.Text(panel, 13, "text")
  hint:SetPoint("TOPLEFT", logo, "BOTTOMLEFT", 0, -18)
  hint:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
  hint:SetJustifyH("LEFT")
  hint:SetText(L["All settings are in the addon window. You can also open it with /boh."])

  local open = S.Button(panel, L["Open the window"], 200, 28, function()
    closeGameSettings()
    ns.ToggleWindow(true)
  end, true)
  open:SetPoint("TOPLEFT", hint, "BOTTOMLEFT", 0, -14)
end

function ns.InitSettingsPanel()
  local panel = CreateFrame("Frame")
  panel.name = NAME
  panel:SetScript("OnShow", function(self)
    if not self.built then self.built = true; buildSettingsPanel(self) end -- built late: theme and language are loaded
  end)
  if Settings and Settings.RegisterCanvasLayoutCategory then
    local category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
    Settings.RegisterAddOnCategory(category)
  elseif InterfaceOptions_AddCategory then
    InterfaceOptions_AddCategory(panel)
  end
end

-- Slash commands -------------------------------------------------------------
SLASH_BLOODOFHEROESFOREVER1 = "/boh"
SlashCmdList.BLOODOFHEROESFOREVER = function(msg)
  msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  local size = msg:match("^size%s+(%d+)$")
  local verArg = msg:match("^version%s*(%a*)$")
  if verArg then
    ns.VersionCommand(verArg)
  elseif size then
    ns.db.pinSize = tonumber(size)
    ns.db.pinSize = ns.PinSize()
    ns.Print(L["icon size = %d"]:format(ns.db.pinSize))
    ns.Refresh()
  elseif msg == "route" or msg == "start" then
    if not ns.db.routeOn then ns.StartRoute() end
  elseif msg == "bug" then
    ns.ReportBug()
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
    ns.Print("/boh route | stop | skip | reverse | nearest | zone | both | reset | on | off | size N | bug")
    ns.Print("/boh version [on|off] - " .. L["new version alert"])
  else
    ns.ToggleWindow()
  end
end
