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

local window = checkbox(addon.L["ModuleName LootUI"], -54, function(value)
    setMode("LootUI", value)
end)
local fast = checkbox(addon.L["ModuleName FastLoot"], -90, function(value)
    setMode("FastLoot", value)
end)
local moderate = checkbox(addon.L["LootUI Option Loot Speed Moderate"], -126, function(value)
    addon.SetDBValue("FastLoot_Speed", value and 1 or 2, true)
    addon.LootUI.FastLoot:UpdateLootSpeed()
end)

local configure = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
configure:SetSize(180, 24)
configure:SetPoint("TOPLEFT", 20, -174)
configure:SetText("Configure Loot Window")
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
note:SetText("Loot Window includes fast looting. Enable Fast Loot on its own to use the game’s loot window. If Plumber is also installed, turn off its Loot Window and Fast Loot before enabling these options.")

function panel:Refresh()
    local enabled = addon.GetDBBool("LootUI")
    window:SetChecked(enabled)
    fast:SetChecked(enabled or addon.GetDBBool("FastLoot"))
    fast:SetEnabled(not enabled)
    moderate:SetChecked(addon.LootUI.FastLoot:GetSelectedLootSpeed() == 1)
    configure:SetEnabled(enabled)
end
panel:SetScript("OnShow", panel.Refresh)
