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
local function checkbox(key, text, y, help)
    local button = CreateFrame("CheckButton", nil, content, "UICheckButtonTemplate")
    checks[key] = button
    button:SetPoint("TOPLEFT", 16, y)
    button.Text:SetText(text)
    button:SetHitRectInsets(0, -button.Text:GetStringWidth(), 0, 0)
    Redux:SetOptionTooltip(button, text, help)
    button:SetScript("OnClick", function(self)
        addon.db[key] = self:GetChecked() == true
        if key == "enabled" or key == "itemCounts" then addon.UpdateTracking() end
        if (key == "unitHealth" or key == "enabled") and not addon.db[key] then addon.RestoreHealth() end
        panel:Refresh()
    end)
end
checkbox("enabled", "Enable tooltip enhancements", -48, "Apply your selected Redux enhancements when a tooltip opens. Turning this off also pauses inventory tracking.")
checkbox("classColor", "Class colors for player names and classes", -82, "Use the player’s class color for their name and class on unit tooltips.")
checkbox("spellIcons", "Show spell and aura icons", -112, "Place the spell or aura icon beside its name, including on action buttons.")
checkbox("spellStats", "Show spell DPS and damage per mana", -142, "Estimate damage per casting second and per mana from English spell text. Instant casts use the global cooldown.")
checkbox("guildColor", "Color guild names", -172, "Apply the selected guild color to the guild line on player tooltips.")
checkbox("guildRank", "Show guild rank", -202, "Append the player’s guild rank to the guild name when available.")

checkbox("itemLevel", "Show item level beneath equipment names", -382, "Show the specific item’s level directly below its name on equippable gear.")
checkbox("itemCounts", "Show bag and personal bank counts", -414, "Show quantities in your bags and personal bank. Visit the bank to refresh its saved count.")
checkbox("altCounts", "Include recorded characters", -446, "Include characters recorded with this item in their bags or bank, with the last scan date. Requires item counts.")

checkbox("vendorPrice", "Show vendor sell price for the stack", -478, "Show what a vendor pays for the hovered item or bag stack.")
checkbox("itemID", "Show item IDs", -508, "Display the numeric item ID on item tooltips.")
checkbox("spellID", "Show spell and aura IDs", -538, "Display the numeric spell ID on spell and aura tooltips.")
checkbox("unitHealth", "Show unit health above the tooltip", -568, "Show a health bar with current health and percentage above the unit tooltip.")
checkbox("unitTarget", "Show the unit's target", -598, "Show whom the hovered unit is targeting. Your character is marked when targeted.")
checkbox("playerTitles", "Show player titles", -628, "Include the player’s active title alongside their name.")
checkbox("statusTags", "Show AFK and DND tags", -658, "Mark players who are away or have Do Not Disturb enabled.")
checkbox("pvpColor", "Color the PvP line", -688, "Highlight the PvP status line in orange.")
checkbox("deadNames", "Grey out dead units' names", -718, "Display the names of dead units and ghosts in grey.")
checkbox("raidMarkers", "Show raid target markers", -748, "Show the assigned raid target icon beside the unit’s name.")
checkbox("levelDetails", "Show difficulty-colored level and unit details", -778, "Color the level by difficulty. Include gender, race and class for players, or creature type for NPCs.")

local function button(text, x, y, width)
    local b = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
    b:SetPoint("TOPLEFT", x, y)
    b:SetSize(width, 24)
    b:SetText(text)
    return b
end
local picker = button("Guild color", 210, -176, 110)
Redux:SetOptionTooltip(picker, "Guild color", "Choose the color used for guild names. Enable guild name coloring to apply it.")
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
Redux:SetOptionTooltip(anchor, "Tooltip position", "Use the game default, follow the cursor, or anchor tooltips to a fixed screen position.")
anchor:SetScript("OnClick", function(self)
    MenuUtil.CreateContextMenu(self, function(_, root)
        for _, option in ipairs(addon.anchors) do
            local value = option[1]
            local choice = root:CreateRadio(option[2], function() return addon.db.anchor == value end, function()
                addon.db.anchor = value
                panel:Refresh()
            end)
            local help = value == "DEFAULT" and "Let the game choose where to place tooltips."
                or value:find("CURSOR", 1, true) and "Follow the pointer using this anchor and your offsets."
                or "Keep tooltips at this screen position, adjusted by your offsets."
            Redux:SetChoiceTooltip(choice, option[2], help)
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
    Redux:SetOptionTooltip(box, text, key == "x"
        and "Move right with positive values or left with negative values. Press Enter to apply."
        or "Move up with positive values or down with negative values. Press Enter to apply.")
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
