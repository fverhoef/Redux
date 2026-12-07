local addonName, addon = ...
local panel = CreateFrame("Frame")
Redux:RegisterModule("Loot", "Loot", panel)
local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
scroll:SetPoint("TOPLEFT", 0, -4)
scroll:SetPoint("BOTTOMRIGHT", -30, 8)
local content = CreateFrame("Frame", nil, scroll)
scroll:SetScrollChild(content)
scroll:SetScript("OnSizeChanged", function(_, width) content:SetWidth(width) end)

local refreshers = {}
local defaults = {LootUI_HotkeyName = "E", LootUI_NewTransmogIcon = true}
local apply = function() addon.ApplySettings() end
local y = -16
local function nextRow(height)
    local top = y
    y = y - height
    return top
end

local function label(text, x, top, font)
    local region = content:CreateFontString(nil, "ARTWORK", font or "GameFontNormal")
    region:SetPoint("TOPLEFT", x, top)
    region:SetText(text)
    return region
end

local function checkButton(title, help)
    local button = CreateFrame("CheckButton", nil, content, "UICheckButtonTemplate")
    button:SetPoint("TOPLEFT", 16, nextRow(28))
    button.Text:SetText(title)
    button:SetHitRectInsets(0, -button.Text:GetStringWidth(), 0, 0)
    Redux:SetOptionTooltip(button, title, help)
    return button
end

local function checkbox(key, title, help, default)
    local button = checkButton(title, help)
    defaults[key] = default == true
    table.insert(refreshers, function() button:SetChecked(addon.db[key]) end)
    button:SetScript("OnClick", function(self)
        addon.db[key] = self:GetChecked() == true
        apply()
    end)
    return button
end

local function button(title, help, x, top, width)
    local control = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
    control:SetPoint("TOPLEFT", x, top)
    control:SetSize(width, 24)
    control:SetText(title)
    Redux:SetOptionTooltip(control, title, help)
    return control
end

local function same(a, b)
    return a == b or (type(a) == "number" and type(b) == "number" and math.abs(a - b) < 0.001)
end

-- choices: {value, name, optional help}
local function selectOption(key, title, help, choices, default)
    local top = nextRow(32)
    label(title, 20, top - 6, "GameFontHighlight")
    local control = button(title, help, 140, top, 205)
    defaults[key] = default
    local function refresh()
        for _, choice in ipairs(choices) do
            if same(addon.db[key], choice[1]) then return control:SetText(choice[2]) end
        end
        control:SetText(tostring(addon.db[key]))
    end
    table.insert(refreshers, refresh)
    control:SetScript("OnClick", function(self)
        MenuUtil.CreateContextMenu(self, function(_, root)
            for _, choice in ipairs(choices) do
                local value, name = choice[1], choice[2]
                local entry = root:CreateRadio(name, function() return same(addon.db[key], value) end, function()
                    addon.db[key] = value
                    apply()
                    refresh()
                end)
                Redux:SetChoiceTooltip(entry, name, choice[3] or help)
            end
        end)
    end)
end

local function heading(text)
    nextRow(10)
    label(text, 16, nextRow(20))
end

label("Redux: Loot", 16, nextRow(36), "GameFontNormalLarge")
checkbox("LootUI", "Use the Redux loot window", "Show a list of received items after auto loot, " ..
    "or select individual items when looting manually. Includes Fast Loot.", true)
local fast = checkButton("Fast Loot", "Collect available items automatically during auto loot. The Redux loot window includes this feature.")
local fastColor = {fast.Text:GetTextColor()}
table.insert(refreshers, function()
    local window = addon.db.LootUI
    fast:SetChecked(window or addon.db.FastLoot)
    fast:SetEnabled(not window)
    fast.Text:SetTextColor((window and GRAY_FONT_COLOR or CreateColor(unpack(fastColor))):GetRGB())
end)
defaults.FastLoot = true
fast:SetScript("OnClick", function(self)
    addon.db.FastLoot = self:GetChecked() == true
    apply()
end)
selectOption("FastLoot_Speed", "Loot speed", "Choose when automatic looting starts.", {
    {2, "Maximum", "Start collecting items as soon as loot is ready, before the loot window opens.\n\n" ..
        "|cffff4800Other addons that rely on tracking looted items might break at this speed.|r"},
    {1, "Moderate", "Start collecting items when the loot session opens, giving other addons time to inspect the loot."},
}, 2)

heading("Loot window")
checkbox("LootUI_ForceAutoLoot", "Force auto loot", "Always auto loot while Auto Loot is on in the game's settings, " ..
    "to counter the occasional auto loot failure. Hold the auto loot key to loot manually.", true)
checkbox("LootUI_LootUnderMouse", LOOT_UNDER_MOUSE_TEXT or "Open loot window at mouse",
    "While looting manually, the window appears under the mouse.")
checkbox("LootUI_UseHotkey", "Press a key to take all items", "While looting manually, press the key below to take all items.", true)

local keyTop = nextRow(32)
label("Take all key", 20, keyTop - 6, "GameFontHighlight")
local keyButton = button("Take all key", "Click, then press the key that takes all items. Shift, Ctrl and Alt also work in combat. " ..
    "Other keys only work out of combat. Press Escape to cancel.", 140, keyTop, 205)
local function refreshKey()
    local key = addon.db.LootUI_HotkeyName
    keyButton:SetText(addon.modifierNames[key] or GetBindingText(key))
    keyButton:SetEnabled(addon.db.LootUI_UseHotkey)
end
table.insert(refreshers, refreshKey)
local function stopListening(self)
    self:SetScript("OnKeyDown", nil)
    self:UnregisterEvent("PLAYER_REGEN_DISABLED")
    if not InCombatLockdown() then
        self:SetPropagateKeyboardInput(true)
        self:EnableKeyboard(false)
    end
    if addon.db then refreshKey() end
end
keyButton:SetScript("OnClick", function(self)
    if InCombatLockdown() then return end
    self:SetText("Press a key")
    self:EnableKeyboard(true)
    self:SetPropagateKeyboardInput(false)
    self:RegisterEvent("PLAYER_REGEN_DISABLED")
    self:SetScript("OnKeyDown", function(_, key)
        if key ~= "ESCAPE" then
            addon.db.LootUI_HotkeyName = key
            apply()
        end
        stopListening(self)
    end)
end)
keyButton:SetScript("OnEvent", stopListening)
keyButton:SetScript("OnHide", function(self)
    if self:GetScript("OnKeyDown") then stopListening(self) end
end)

checkbox("LootUI_ShowItemCount", "Show number of owned items", "Show how many of each item you own on its icon. " ..
    "Currencies show the amount owned when it is over 9,999.")
if addon.TransmogEnabled() then
    checkbox("LootUI_NewTransmogIcon", "Mark uncollected appearances",
        "Add a marker |A:Crosshair_Transmogrify_32:16:16|a if you have not collected the item's appearance.", true)
end
checkbox("LootUI_UseCustomColor", "Use custom quality colors", "Use the item quality colors set in Options > Accessibility > Colors.")
checkbox("LootUI_CombineItem", "Combine junk items", "Show all junk items you receive on a single row.", true)
checkbox("LootUI_GrowUpwards", "Grow upwards", "When enabled: the bottom left of the window stays still, " ..
    "and new notifications appear above the old ones.\n\nWhen disabled: the top left of the window stays still, " ..
    "and new notifications appear below the old ones.")
checkbox("LootUI_LowFrameStrata", "Send to back", "Place the notifications behind other UI. Doesn't affect manual looting.")
checkbox("LootUI_HideTitle", "Hide \"You received\" text", "Hide the \"You received\" text at the top of the notifications.")
checkbox("LootUI_ShowAllMoneyChange", "Show any money changes", "Show money earned from all sources, not just loot.")
checkbox("LootUI_ShowAllCurrencyChange", "Show any currency changes", "Show currencies earned from all sources, not just loot.\n\n" ..
    "|cffff4800You may sometimes see currencies that are not shown in the chat window.|r")

heading("Appearance")
local fontSizes, pages, delays, opacities = {}, {}, {}, {}
for size = 10, 16 do table.insert(fontSizes, {size, tostring(size)}) end
for count = 5, 8 do table.insert(pages, {count, tostring(count)}) end
for step = 1, 4 do table.insert(delays, {step / 4, step == 4 and "1 second" or (step / 4) .. " seconds"}) end
for step = 0, 10 do table.insert(opacities, {step / 10, (step * 10) .. "%"}) end
selectOption("LootUI_FontSize", FONT_SIZE or "Font size", "Choose the size of the item names.", fontSizes, 12)
selectOption("LootUI_ItemsPerPage", "Items per page", "Choose how many received items show at once. " ..
    "The rest wait for the next page. Doesn't affect manual looting.", pages, 6)
selectOption("LootUI_FadeDelayPerItem", "Fade delay", "Choose how much longer notifications stay for each item shown.", delays, 0.25)
selectOption("LootUI_BackgroundAlpha", "Opacity", "Set the background's opacity for notifications. Doesn't affect manual looting.", opacities, 0.5)

nextRow(8)
local buttonTop = nextRow(32)
local preview = button("Preview and move window", "Show sample loot. Drag it to move the window, then close it or right-click it.", 20, buttonTop, 190)
preview:SetScript("OnClick", function()
    if not InCombatLockdown() then HideUIPanel(SettingsPanel) end
    addon.ShowPreview()
end)
local reset = button(HUD_EDIT_MODE_RESET_POSITION or "Reset position", "Move the window back to its default position.", 220, buttonTop, 160)
reset:SetScript("OnClick", function() addon.ResetPosition() end)
content:SetSize(420, 16 - y)

function panel:Refresh()
    if addon.db then for _, refresh in ipairs(refreshers) do refresh() end end
end
panel:SetScript("OnShow", panel.Refresh)

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(self, _, name)
    if name ~= addonName then return end
    self:UnregisterEvent("ADDON_LOADED")
    Redux_LootDB = type(Redux_LootDB) == "table" and Redux_LootDB or {}
    addon.db = Redux_LootDB
    for key, value in pairs(defaults) do
        if addon.db[key] == nil then addon.db[key] = value end
    end
    addon.db.LootUI_ShowReputation, addon.db.LootUI_ReplaceDefaultAlert = nil, nil
    addon.InitializeLoot(addon.db)
end)
