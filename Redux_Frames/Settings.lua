local addonName, addon = ...
local panel = CreateFrame("Frame")
Redux:RegisterModule("Frames", "Frames", panel)
local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
scroll:SetPoint("TOPLEFT", 0, -4)
scroll:SetPoint("BOTTOMRIGHT", -30, 8)
local content = CreateFrame("Frame", nil, scroll)
content:SetSize(420, 565)
scroll:SetScrollChild(content)
scroll:SetScript("OnSizeChanged", function(_, width) content:SetWidth(width) end)

local refreshers, defaults = {}, {}
local function label(text, x, y, font)
    local region = content:CreateFontString(nil, "ARTWORK", font or "GameFontNormal")
    region:SetPoint("TOPLEFT", x, y)
    region:SetText(text)
end

local function checkbox(key, title, help, y, apply)
    local button = CreateFrame("CheckButton", nil, content, "UICheckButtonTemplate")
    button:SetPoint("TOPLEFT", 16, y)
    button.Text:SetText(title)
    button:SetHitRectInsets(0, -button.Text:GetStringWidth(), 0, 0)
    Redux:SetOptionTooltip(button, title, help)
    defaults[key] = true
    table.insert(refreshers, function() button:SetChecked(addon.db[key]) end)
    button:SetScript("OnClick", function(self)
        addon.db[key] = self:GetChecked() == true
        apply()
    end)
end

local function button(title, help, x, y, width)
    local control = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
    control:SetPoint("TOPLEFT", x, y)
    control:SetSize(width, 24)
    control:SetText(title)
    Redux:SetOptionTooltip(control, title, help)
    return control
end

local function selectOption(key, title, help, choices, y, apply, defaultValue)
    label(title, 20, y-6, "GameFontHighlight")
    local control = button(title, help, 140, y, 205)
    defaults[key] = defaultValue or choices[1][1]
    local function refresh()
        for _, choice in ipairs(choices) do
            if addon.db[key] == choice[1] then control:SetText(choice[2]); return end
        end
    end
    table.insert(refreshers, refresh)
    control:SetScript("OnClick", function(self)
        MenuUtil.CreateContextMenu(self, function(_, root)
            for _, choice in ipairs(choices) do
                local value, name = choice[1], choice[2]
                if key ~= "indicator" or value == "off" or C_Texture.GetAtlasInfo(value) then
                    local entry = root:CreateRadio(name, function() return addon.db[key] == value end, function()
                        addon.db[key] = value
                        apply()
                        refresh()
                    end)
                    Redux:SetChoiceTooltip(entry, name, help)
                end
            end
        end)
    end)
end

local function colorPicker(key, title, help, x, width)
    local control = button(title, help, x, -451, width)
    local swatch = control:CreateTexture(nil, "OVERLAY")
    swatch:SetSize(14,14)
    swatch:SetPoint("LEFT", control, "RIGHT", 4, 0)
    local function refresh() swatch:SetColorTexture(addon.TimerColor(key)) end
    table.insert(refreshers, refresh)
    control:SetScript("OnClick", function()
        local previous = addon.db[key]
        local r,g,b = addon.TimerColor(key)
        ColorPickerFrame:SetupColorPickerAndShow({
            r=r, g=g, b=b,
            swatchFunc=function()
                addon.db[key] = {ColorPickerFrame:GetColorRGB()}
                addon.UpdateTimerStyle()
                refresh()
            end,
            cancelFunc=function()
                addon.db[key] = previous
                addon.UpdateTimerStyle()
                refresh()
            end,
        })
    end)
end

label("Redux: Frames", 16, -16, "GameFontNormalLarge")
label("Action buttons", 16, -53)
checkbox("rangeColor", "Color out-of-range buttons red", "Tint the full button when its action is out of range.", -71, addon.UpdateRangeColor)
label("Unit frames", 16, -119)
label("Nameplates", 16, -224)
local function textField(key, title, scope, y)
    selectOption(key, title, "Always show the selected " .. title:lower() .. " format on " .. scope ..
        ". Game default follows Blizzard's text and mouseover settings.", addon.textChoices, y, addon.RefreshUnits)
end
textField("unitHealth", "Health text", "unit frames", -141)
textField("unitPower", "Power text", "unit frames", -172)
textField("plateHealth", "Health text", "nameplates", -246)
textField("platePower", "Power text", "nameplates, beside health when there is no visible power bar", -277)
selectOption("indicator", "Target indicator", "Choose the arrows shown on either side of your target's nameplate.", addon.indicators, -308, addon.RefreshUnits, "CovenantSanctum-Renown-Arrow")
label("Player cast bar", 16, -354)
checkbox("castPushback", "Show total pushback on the cast timer", "Show seconds added to a cast or lost from a channel beside the countdown. Enable the player cast timer in Edit Mode.", -373, addon.UpdatePushback)
local sizes = {{"default", "Game default"}}
for i=8,32 do table.insert(sizes, {i, tostring(i)}) end
selectOption("timerSize", "Timer font size", "Choose the size of the countdown and pushback text.", sizes, -415, addon.UpdateTimerStyle)
colorPicker("timerColor", "Countdown color", "Choose the color of the normal cast countdown.", 20, 130)
colorPicker("pushbackColor", "Pushback color", "Choose the color of the cumulative pushback in parentheses.", 180, 126)

local reset = button("Reset timer appearance", "Restore the original timer font size and countdown color, and the default red pushback color.", 20, -491, 195)
reset:SetScript("OnClick", function()
    addon.db.timerColor, addon.db.pushbackColor, addon.db.timerSize = nil, nil, "default"
    addon.UpdateTimerStyle()
    panel:Refresh()
end)

function panel:Refresh()
    if addon.db then for _, refresh in ipairs(refreshers) do refresh() end end
end
panel:SetScript("OnShow", panel.Refresh)

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(self, _, name)
    if name ~= addonName then return end
    self:UnregisterEvent("ADDON_LOADED")
    Redux_FramesDB = type(Redux_FramesDB) == "table" and Redux_FramesDB or {}
    addon.db = Redux_FramesDB
    for key, value in pairs(defaults) do
        if addon.db[key] == nil then addon.db[key] = value end
    end
    addon.InitializeRangeColor()
    addon.InitializePushback()
    addon.InitializeUnits()
end)
