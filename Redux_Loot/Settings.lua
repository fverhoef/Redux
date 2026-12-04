local _, addon = ...
local panel = CreateFrame("Frame")
Redux:RegisterModule("Loot", "Loot", panel)
local main = addon.LootUI.MainFrame

local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
title:SetPoint("TOPLEFT", 16, -16)
title:SetText("Redux: Loot")

local function checkbox(label, y, onClick)
    local check = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
    check:SetPoint("TOPLEFT", 16, y)
    check.Text:SetText(label)
    check:SetHitRectInsets(0, -check.Text:GetStringWidth(), 0, 0)
    check:SetScript("OnClick", function(self)
        onClick(self:GetChecked())
        panel:Refresh()
    end)
    return check
end

local function setMode(key, value)
    addon.SetDBValue(key, value, true)
    addon.LootUI.TryResolveSystemStatus()
end

local window = checkbox("Use Plumber's custom loot window", -90, function(value)
    setMode("LootUI", value)
end)
local fast = checkbox(addon.L["ModuleName FastLoot"], -54, function(value)
    setMode("FastLoot", value)
end)
local fastLoot = addon.LootUI.FastLoot
local speedLabel = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
speedLabel:SetPoint("TOPLEFT", 20, -134)
speedLabel:SetText(addon.L["LootUI Option Loot Speed"])
local speed = CreateFrame("DropdownButton", nil, panel, "WowStyle1DropdownTemplate")
speed:SetPoint("LEFT", speedLabel, "RIGHT", 12, 0)
speed:SetWidth(150)
local function buildSpeedMenu(_, root)
    -- The shared list is ordered Moderate, Maximum. Present the default first.
    for i = #fastLoot.LootSpeedOptions, 1, -1 do
        local option = fastLoot.LootSpeedOptions[i]
        local choice = root:CreateRadio(option.label, function()
            return fastLoot:GetSelectedLootSpeed() == option.value
        end, function()
            addon.SetDBValue(fastLoot.LootSpeedDBKey, option.value, true)
            fastLoot:UpdateLootSpeed()
        end)
        Redux:SetChoiceTooltip(choice, option.label, option.tooltip)
    end
end
Redux:SetOptionTooltip(speed, speedLabel:GetText(), "Choose when automatic looting starts. This applies to both loot windows.")
Redux:SetOptionTooltip(window, window.Text:GetText(), "Show a list of received items after auto loot, or select individual items when looting manually.")
Redux:SetOptionTooltip(fast, fast.Text:GetText(), "Collect available items automatically during auto loot. The custom loot window includes this feature.")

local configure = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
configure:SetSize(210, 24)
configure:SetPoint("TOPLEFT", 20, -174)
configure:SetText("Preview and configure window")
Redux:SetOptionTooltip(configure, configure:GetText(), "Preview sample loot, move the window, and change its appearance and controls.")
configure:SetScript("OnClick", function()
    HideUIPanel(SettingsPanel)
    if main.Init then main:Init() end
    main:EnterEditMode()
    main:ShowOptions(true)
end)

local note = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
note:SetPoint("TOPLEFT", configure, "BOTTOMLEFT", 0, -16)
note:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
note:SetJustifyH("LEFT")
note:SetText("The custom window shows what you received after auto loot and lets you pick items during manual looting. It includes Fast Loot. If you also run Plumber, disable its loot features before enabling Redux's.")

function panel:Refresh()
    local enabled = addon.GetDBBool("LootUI")
    window:SetChecked(enabled)
    fast:SetChecked(enabled or addon.GetDBBool("FastLoot"))
    fast:SetEnabled(not enabled)
    speed:GenerateMenu()
end
-- SetupMenu evaluates radio selections immediately, so wait for saved settings.
addon.CallbackRegistry:Register("DBLoaded", function()
    speed:SetupMenu(buildSpeedMenu)
    panel:SetScript("OnShow", panel.Refresh)
    if panel:IsShown() then panel:Refresh() end
end)
