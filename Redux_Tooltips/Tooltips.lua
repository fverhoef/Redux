local addonName, addon = ...
local db
local defaults = {
    enabled = true, classColor = true, spellIcons = true, guildColor = true, guildRank = true,
    unitHealth = true, unitTarget = true, playerTitles = true, statusTags = true,
    pvpColor = true, deadNames = true, raidMarkers = true, levelDetails = true,
    spellID = false, itemID = false, vendorPrice = true, spellStats = true, itemLevel = true, itemCounts = true, altCounts = true,
    red = 0, green = 230 / 255, blue = 0, anchor = "ANCHOR_CURSOR", x = 20, y = 20,
}

addon.anchors = {
    {"DEFAULT", "Game default"},
    {"ANCHOR_CURSOR", "Cursor"}, {"ANCHOR_CURSOR_LEFT", "Cursor left"}, {"ANCHOR_CURSOR_RIGHT", "Cursor right"},
    {"TOPLEFT", "Screen top left"}, {"TOP", "Screen top"}, {"TOPRIGHT", "Screen top right"},
    {"LEFT", "Screen left"}, {"CENTER", "Screen center"}, {"RIGHT", "Screen right"},
    {"BOTTOMLEFT", "Screen bottom left"}, {"BOTTOM", "Screen bottom"}, {"BOTTOMRIGHT", "Screen bottom right"},
}

local isSecret = issecretvalue or function() return false end
local function readableText(value)
    return not isSecret(value) and type(value) == "string" and value ~= ""
end

local function mutable(tooltip)
    return not tooltip:IsForbidden() and not tooltip:IsProtected()
end

local function primary(tooltip, data)
    return db and db.enabled and mutable(tooltip) and tooltip:GetName()
        and (not canaccesstable or canaccesstable(data))
        and (not tooltip.GetPrimaryTooltipData or tooltip:GetPrimaryTooltipData() == data)
end

addon.IsPrimaryTooltip = primary

local function unitTooltip(tooltip, data)
    if not primary(tooltip, data) or not (db.classColor or db.guildColor or db.guildRank) then return end
    if not tooltip.GetUnit then return end
    local _, unit = tooltip:GetUnit()
    if not readableText(unit) then return end
    if C_Secrets and C_Secrets.ShouldUnitIdentityBeSecret then
        local hidden = C_Secrets.ShouldUnitIdentityBeSecret(unit)
        if isSecret(hidden) or hidden then return end
    end
    local player = UnitIsPlayer(unit)
    if isSecret(player) or not player then return end
    local prefix = tooltip:GetName() .. "TextLeft"
    local localizedClass, class = UnitClass(unit)
    local color = db.classColor and readableText(class) and RAID_CLASS_COLORS[class]
    if color and _G[prefix .. 1] then
        _G[prefix .. 1]:SetTextColor(color.r, color.g, color.b)
    end
    local guild, rank
    if db.guildColor or db.guildRank then
        guild, rank = GetGuildInfo(unit)
    end
    local hasGuild = readableText(guild)
    local hasRank = db.guildRank and readableText(rank)
    local foundGuild = false
    for i = 2, tooltip:NumLines() do
        local line = _G[prefix .. i]
        local text = line and line:GetText()
        if readableText(text) then
            local plain = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
            local start, finish
            if hasGuild then start, finish = plain:find(guild, 1, true) end
            if start and (start == 1 or plain:sub(1, start - 1) == "<") then
                foundGuild = true
                if db.guildColor then line:SetTextColor(db.red, db.green, db.blue) end
                if hasRank and not plain:find(rank, finish + 1, true) then
                    line:SetText(text .. " (" .. rank .. ")")
                end
            elseif color and readableText(localizedClass) and plain:find(localizedClass, 1, true) then
                line:SetTextColor(color.r, color.g, color.b)
            end
        end
    end
    if hasGuild and not foundGuild then
        local label = "<" .. guild .. ">"
        if hasRank then label = label .. " (" .. rank .. ")" end
        if db.guildColor then tooltip:AddLine(label, db.red, db.green, db.blue)
        else tooltip:AddLine(label, 1, 1, 1) end
    end
end

function addon.UpdateSpellIcon(tooltip, id)
    if not db.spellIcons then return end
    if isSecret(id) or type(id) ~= "number" or id <= 0 then return end
    local line = _G[tooltip:GetName() .. "TextLeft1"]
    if not line then return end
    local text = line:GetText()
    if readableText(text) and (text:find("|T", 1, true) or text:find("|A", 1, true)) then return end
    local info = C_Spell.GetSpellInfo(id)
    if not readableText(text) then text = info and info.name end
    if not readableText(text) then return end
    local icon = info and info.iconID
    if not isSecret(icon) and type(icon) == "number" and icon > 0 then
        line:SetFormattedText("|T%d:16:16|t %s", icon, text)
    end
end

local function spellTooltip(tooltip, data)
    if primary(tooltip, data) then addon.UpdateSpellIcon(tooltip, data.id) end
end

local function defaultAnchor(tooltip, owner)
    if not db.enabled or db.anchor == "DEFAULT" or not mutable(tooltip) or owner:IsForbidden() then return end
    if db.anchor:sub(1, 7) == "ANCHOR_" then
        tooltip:SetOwner(owner, db.anchor, db.x, db.y)
    else
        tooltip:SetOwner(owner, "ANCHOR_NONE")
        tooltip:ClearAllPoints()
        tooltip:SetPoint(db.anchor, UIParent, db.anchor, db.x, db.y)
    end
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(self, _, name)
    if name ~= addonName then return end
    self:UnregisterEvent("ADDON_LOADED")
    db = type(Redux_TooltipsDB) == "table" and Redux_TooltipsDB or {}
    for key, default in pairs(defaults) do
        if type(db[key]) ~= type(default) then db[key] = default end
    end
    local validAnchor = false
    for _, option in ipairs(addon.anchors) do
        if option[1] == db.anchor then validAnchor = true end
    end
    if not validAnchor then db.anchor = defaults.anchor end
    Redux_TooltipsDB, addon.db = db, db
    addon.InitializeInventory()
    addon.InstallSpellStatsHooks()
    local types = Enum.TooltipDataType
    TooltipDataProcessor.AddLinePreCall(TooltipDataProcessor.AllTypes, addon.SkipStandaloneClass)
    TooltipDataProcessor.AddTooltipPostCall(types.Unit, unitTooltip)
    TooltipDataProcessor.AddTooltipPostCall(types.Spell, spellTooltip)
    TooltipDataProcessor.AddTooltipPostCall(types.Spell, addon.AddSpellStats)
    TooltipDataProcessor.AddTooltipPostCall(types.UnitAura, spellTooltip)
    TooltipDataProcessor.AddTooltipPostCall(types.Unit, addon.AddUnitDetails)
    TooltipDataProcessor.AddTooltipPostCall(types.Item, addon.AddItemDetails)
    TooltipDataProcessor.AddTooltipPostCall(types.Spell, addon.AddSpellID)
    TooltipDataProcessor.AddTooltipPostCall(types.UnitAura, addon.AddSpellID)
    hooksecurefunc("GameTooltip_SetDefaultAnchor", defaultAnchor)
end)
