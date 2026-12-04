local _, addon = ...
local panel = CreateFrame("Frame")
Redux:RegisterModule("Tooltips", "Tooltips", panel)

local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
scroll:SetPoint("TOPLEFT", 0, -4)
scroll:SetPoint("BOTTOMRIGHT", -30, 8)
local content = CreateFrame("Frame", nil, scroll)
content:SetSize(420, 820)
scroll:SetScrollChild(content)
scroll:SetScript("OnSizeChanged", function(_, width) content:SetWidth(width) end)

local function label(text, x, y, font)
    local region = content:CreateFontString(nil, "ARTWORK", font or "GameFontNormal")
    region:SetPoint("TOPLEFT", x, y)
    region:SetText(text)
end
label("Redux: Tooltips", 16, -16, "GameFontNormalLarge")

local checks = {}
local function checkbox(key, text, y)
    local button = CreateFrame("CheckButton", nil, content, "UICheckButtonTemplate")
    checks[key] = button
    button:SetPoint("TOPLEFT", 16, y)
    button.Text:SetText(text)
    button:SetScript("OnClick", function(self)
        addon.db[key] = self:GetChecked() == true
        if key == "enabled" or key == "itemCounts" then addon.UpdateTracking() end
        if (key == "unitHealth" or key == "enabled") and not addon.db[key] then addon.RestoreHealth() end
        panel:Refresh()
    end)
end
checkbox("enabled", "Enable tooltip enhancements", -48)
checkbox("classColor", "Class colors for player names and classes", -82)
checkbox("spellIcons", "Show spell and aura icons", -112)
checkbox("spellStats", "Show spell DPS and damage per mana", -142)
checkbox("guildColor", "Color guild names", -172)
checkbox("guildRank", "Show guild rank", -202)

checkbox("itemLevel", "Show item level beneath equipment names", -382)
checkbox("itemCounts", "Show bag and personal bank counts", -414)
checkbox("altCounts", "Include recorded characters", -446)

checkbox("vendorPrice", "Show vendor sell price for the stack", -478)
checkbox("itemID", "Show item IDs", -508)
checkbox("spellID", "Show spell and aura IDs", -538)
checkbox("unitHealth", "Show unit health above the tooltip", -568)
checkbox("unitTarget", "Show the unit's target", -598)
checkbox("playerTitles", "Show player titles", -628)
checkbox("statusTags", "Show AFK and DND tags", -658)
checkbox("pvpColor", "Color the PvP line", -688)
checkbox("deadNames", "Grey out dead units' names", -718)
checkbox("raidMarkers", "Show raid target markers", -748)
checkbox("levelDetails", "Show difficulty-colored level and unit details", -778)

local function button(text, x, y, width)
    local b = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
    b:SetPoint("TOPLEFT", x, y)
    b:SetSize(width, 24)
    b:SetText(text)
    return b
end
local picker = button("Guild color", 210, -176, 110)
local swatch = picker:CreateTexture(nil, "OVERLAY")
swatch:SetSize(14, 14)
swatch:SetPoint("LEFT", picker, "RIGHT", 6, 0)
picker:SetScript("OnClick", function()
    local db = addon.db
    local r, g, b = db.red, db.green, db.blue
    ColorPickerFrame:SetupColorPickerAndShow({
        r = r, g = g, b = b,
        swatchFunc = function()
            db.red, db.green, db.blue = ColorPickerFrame:GetColorRGB()
            swatch:SetColorTexture(db.red, db.green, db.blue)
        end,
        cancelFunc = function()
            db.red, db.green, db.blue = r, g, b
            swatch:SetColorTexture(r, g, b)
        end,
    })
end)

label("Tooltip position", 20, -242)
local anchor = button("", 20, -266, 190)
anchor:SetScript("OnClick", function(self)
    MenuUtil.CreateContextMenu(self, function(_, root)
        for _, option in ipairs(addon.anchors) do
            local value = option[1]
            root:CreateRadio(option[2], function() return addon.db.anchor == value end, function()
                addon.db.anchor = value
                panel:Refresh()
            end)
        end
    end)
end)

local function offset(key, text, x)
    label(text, x, -311)
    local box = CreateFrame("EditBox", nil, content, "InputBoxTemplate")
    box:SetPoint("TOPLEFT", x + 6, -332)
    box:SetSize(84, 24)
    box:SetAutoFocus(false)
    box:SetMaxLetters(5)
    box:SetScript("OnEditFocusLost", function(self)
        local value = tonumber(self:GetText())
        if value then addon.db[key] = math.max(-4096, math.min(4096, math.floor(value))) end
        self:SetText(tostring(addon.db[key]))
    end)
    box:SetScript("OnEnterPressed", box.ClearFocus)
    box:SetScript("OnEscapePressed", function(self)
        self:SetText(tostring(addon.db[key]))
        self:ClearFocus()
    end)
    return box
end
local x = offset("x", "Horizontal offset", 20)
local y = offset("y", "Vertical offset", 160)

function panel:Refresh()
    local db = addon.db
    for key, check in pairs(checks) do
        check:SetChecked(db[key])
        check:SetEnabled(key == "enabled" or (db.enabled and (key ~= "altCounts" or db.itemCounts)))
    end
    swatch:SetColorTexture(db.red, db.green, db.blue)
    picker:SetEnabled(db.enabled and db.guildColor)
    for _, option in ipairs(addon.anchors) do
        if db.anchor == option[1] then anchor:SetText(option[2]) end
    end
    anchor:SetEnabled(db.enabled)
    for key, box in pairs({x = x, y = y}) do
        box:SetText(tostring(db[key]))
        box:SetEnabled(db.enabled and db.anchor ~= "DEFAULT")
    end
end
panel:SetScript("OnShow", panel.Refresh)
