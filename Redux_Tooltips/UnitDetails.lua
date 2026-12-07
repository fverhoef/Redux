local _, addon = ...
local secret = issecretvalue or function() return false end
local function valid(value)
    return not secret(value) and value ~= nil
end

local function text(value)
    return valid(value) and type(value) == "string" and value ~= ""
end

local function identity(unit)
    if not text(unit) then return false end
    if C_Secrets and C_Secrets.ShouldUnitIdentityBeSecret then
        local hidden = C_Secrets.ShouldUnitIdentityBeSecret(unit)
        if not valid(hidden) or hidden then return false end
    end
    return true
end

local function unitColor(unit, player)
    if player then
        local _, class = UnitClass(unit)
        return text(class) and RAID_CLASS_COLORS[class]
    end
    local reaction = UnitReaction(unit, "player")
    return valid(reaction) and FACTION_BAR_COLORS[reaction]
end

local function stripColor(s)
    return s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
end

-- Consume the native class-only row before layout so the next row moves up.
function addon.SkipStandaloneClass(tooltip, line)
    if not addon.db.levelDetails or not addon.db.enabled or tooltip:IsForbidden() then return end
    local info = tooltip:GetProcessingTooltipInfo()
    if not info or info ~= tooltip:GetPrimaryTooltipInfo() then return end
    local data = info.tooltipData
    if not data or not addon.IsPrimaryTooltip(tooltip, data) or secret(data.type)
        or data.type ~= Enum.TooltipDataType.Unit or not data.lines or data.lines[1] == line then return end
    if canaccesstable and not canaccesstable(line) then return end
    local raw, right = line.leftText, line.rightText
    if not text(raw) or secret(right) or text(right) then return end
    if not tooltip.GetUnit then return end
    local _, unit = tooltip:GetUnit()
    if not identity(unit) then return end
    local player = UnitIsPlayer(unit)
    if not valid(player) or not player then return end
    local class = UnitClass(unit)
    if not text(class) or stripColor(raw):match("^%s*(.-)%s*$") ~= class then return end
    local level = UnitLevel(unit)
    return valid(level) and level ~= 0
end

local function decorateName(line, unit, player, db)
    local raw = line:GetText()
    if not text(raw) then return end
    local value = raw
    if player and db.playerTitles and UnitPVPName then
        local titled, name = UnitPVPName(unit), UnitName(unit)
        if text(titled) and text(name) and titled ~= name and not value:find(titled, 1, true) then
            local first, last = value:find(name, 1, true)
            if first then value = value:sub(1, first - 1) .. titled .. value:sub(last + 1) end
        end
    end
    if db.deadNames then
        local dead = UnitIsDeadOrGhost(unit)
        if valid(dead) and dead then
            value = stripColor(value)
            line:SetTextColor(0.49, 0.49, 0.49)
        end
    end
    if db.raidMarkers then
        local index = GetRaidTargetIndex(unit)
        if valid(index) and index >= 1 and index <= 8 and not value:lower():find("raidtargeting", 1, true) then
            value = ("|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_%d:14|t "):format(index) .. value
        end
    end
    if player and db.statusTags then
        local afk, dnd = UnitIsAFK(unit), UnitIsDND(unit)
        local tag, color
        if valid(afk) and afk then tag, color = AFK or "AFK", "|cffff5555"
        elseif valid(dnd) and dnd then tag, color = DND or "DND", "|cffffff00" end
        if tag and not value:find("<" .. tag .. ">", 1, true) then
            value = value .. " " .. color .. "<" .. tag .. ">|r"
        end
    end
    if value ~= raw then line:SetText(value) end
end

-- Same ranges as Forever's nameplate level badge; Blizzard's quest formula greys mobs out too early here.
local function difficultyColor(unit)
    local mine, theirs = UnitEffectiveLevel("player"), UnitEffectiveLevel(unit)
    local range = C_QuestLog.GetTrivialRange and C_QuestLog.GetTrivialRange()
    if not valid(mine) or not valid(theirs) or not valid(range) then return end
    local diff = theirs - mine
    if diff < -range then return TRIVIAL_DIFFICULTY_COLOR end
    if diff <= -3 then return EASY_DIFFICULTY_COLOR end
    if diff <= 2 then return FAIR_DIFFICULTY_COLOR end
    return diff <= 4 and DIFFICULT_DIFFICULTY_COLOR or IMPOSSIBLE_DIFFICULTY_COLOR
end

local function levelText(unit, player)
    local level = UnitLevel(unit)
    if not valid(level) or level == 0 then return end
    local color = level < 0 and {r=1,g=0.1,b=0.1} or difficultyColor(unit)
    local function colored(value, c)
        if not c then return value end
        return ("|cff%02x%02x%02x%s|r"):format(math.floor(c.r*255+0.5), math.floor(c.g*255+0.5), math.floor(c.b*255+0.5), value)
    end
    local parts = {colored(level < 0 and "??" or tostring(level), color)}
    if player then
        local sex, race, class = UnitSex(unit), UnitRace(unit), UnitClass(unit)
        if valid(sex) then parts[#parts+1] = sex == 2 and MALE or sex == 3 and FEMALE or nil end
        if text(race) then parts[#parts+1] = race end
        if text(class) then
            local c = addon.db.classColor and unitColor(unit, true)
            parts[#parts+1] = c and colored(class, c) or class
        end
    else
        local kind = UnitCreatureType(unit)
        if text(kind) then parts[#parts+1] = kind end
    end
    return table.concat(parts, " ")
end

local function addTarget(tooltip, unit)
    local target = unit .. "target"
    if not identity(target) then return end
    local exists = UnitExists(target)
    if not valid(exists) or not exists then return end
    local you = UnitIsUnit(target, "player")
    local name = UnitName(target)
    if not text(name) or not valid(you) then return end
    local player = UnitIsPlayer(target)
    local c = valid(player) and unitColor(target, player)
    if you then
        tooltip:AddDoubleLine(TARGET or "Target", "<" .. (YOU or "You") .. ">", 1, 0.5, 0.5, 1, 0.2, 0.2)
    else
        tooltip:AddDoubleLine(TARGET or "Target", name, 1, 0.5, 0.5, c and c.r or 1, c and c.g or 1, c and c.b or 1)
    end
end

-- Decorate the game's own bar, retaining its native health updates.
local health
function addon.RestoreHealth()
    if not health or not health.unit then return end
    local bar = health.bar
    health.unit = nil
    health.overlay:Hide()
    health.track:Hide()
    bar:ClearAllPoints()
    for _, point in ipairs(health.points) do bar:SetPoint(unpack(point)) end
    bar:SetHeight(health.height)
    bar:SetStatusBarColor(unpack(health.color))
end

local function refreshHealth()
    local unit = health.unit
    if not unit then return end
    local value, maximum = UnitHealth(unit), UnitHealthMax(unit)
    local dead = UnitIsDeadOrGhost(unit)
    if valid(dead) and dead then
        health.label:SetText(DEAD or "Dead")
    elseif secret(value) or secret(maximum) then
        local percent = UnitHealthPercent(unit, false, CurveConstants.ScaleTo100)
        health.label:SetFormattedText("%s (%d%%)", AbbreviateNumbers(value), percent)
    elseif value and maximum and maximum > 0 then
        local amount = value > 1000 and ("%.1fk"):format(value / 1000) or tostring(value)
        health.label:SetFormattedText("%s (%d%%)", amount, math.floor(value * 100 / maximum + 0.5))
    else
        health.label:SetText("")
    end
end

-- Use a single tooltip border sized for this bar. The tooltip's large atlas
-- corners contain transparent padding and distort when squeezed to bar height.
local function styleBorder(frame, tooltip)
    local backdrop = tooltip.GetBackdrop and tooltip:GetBackdrop()
    local customEdge = backdrop and backdrop.edgeFile
    frame:SetBackdrop({edgeFile=customEdge or [[Interface\Tooltips\UI-Tooltip-Border]], edgeSize=9})
    if customEdge then
        frame:SetBackdropBorderColor(tooltip:GetBackdropBorderColor())
    else
        frame:SetBackdropBorderColor(1, 0.82, 0.55, 1)
    end
end

local function showHealth(tooltip, unit, player)
    if tooltip ~= GameTooltip or not GameTooltipStatusBar then return end
    local bar = GameTooltipStatusBar
    if not health then
        local track = bar:CreateTexture(nil, "BACKGROUND", nil, -8)
        track:SetAllPoints(bar)
        track:SetColorTexture(0.035, 0.035, 0.045, 1)
        local overlay = CreateFrame("Frame", nil, bar, "BackdropTemplate")
        overlay:SetPoint("TOPLEFT", bar, "TOPLEFT", -2, 2)
        overlay:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 2, -2)
        health = {bar=bar, track=track, overlay=overlay, label=overlay:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")}
        local font = health.label:GetFont()
        health.label:SetFont(font, 10, "OUTLINE")
        health.label:SetPoint("CENTER")
        bar:HookScript("OnValueChanged", refreshHealth)
        tooltip:HookScript("OnHide", addon.RestoreHealth)
        tooltip:HookScript("OnTooltipCleared", addon.RestoreHealth)
    end
    if not health.unit then
        styleBorder(health.overlay, tooltip)
        health.points = {}
        for i = 1, bar:GetNumPoints() do health.points[i] = {bar:GetPoint(i)} end
        health.height, health.color = bar:GetHeight(), {bar:GetStatusBarColor()}
    end
    health.unit = unit
    bar:ClearAllPoints()
    bar:SetPoint("BOTTOMLEFT", tooltip, "TOPLEFT", 2, 3)
    bar:SetPoint("BOTTOMRIGHT", tooltip, "TOPRIGHT", -2, 3)
    bar:SetHeight(10)
    local c = unitColor(unit, player)
    if c then bar:SetStatusBarColor(c.r,c.g,c.b) end
    health.track:Show()
    health.overlay:Show()
    refreshHealth()
end

function addon.AddUnitDetails(tooltip, data)
    if not addon.IsPrimaryTooltip(tooltip, data) then return end
    if not tooltip.GetUnit then return end
    local _, unit = tooltip:GetUnit()
    if not identity(unit) then return end
    local player = UnitIsPlayer(unit)
    if secret(player) then return end
    local db, prefix = addon.db, tooltip:GetName() .. "TextLeft"
    local title = _G[prefix .. 1]
    if title then decorateName(title, unit, player, db) end
    local hasTarget, hasLevel = false, false
    for i = 2, tooltip:NumLines() do
        local line = _G[prefix .. i]
        local raw = line and line:GetText()
        if text(raw) then
            local value = stripColor(raw)
            if value == (TARGET or "Target") then hasTarget = true end
            if db.pvpColor and (value == (PVP or "PvP") or value == PVP_ENABLED) then line:SetTextColor(0.86,0.47,0.12) end
            local lineData = data.lines and data.lines[i]
            local kind = lineData and lineData.type
            local levelKind = Enum.TooltipDataLineType and Enum.TooltipDataLineType.UnitLevel
            if db.levelDetails and not hasLevel and ((levelKind and valid(kind) and kind == levelKind)
                or value:find((LEVEL or "Level") .. " ", 1, true) == 1) then
                local replacement = levelText(unit, player)
                if replacement then line:SetText(replacement); line:SetTextColor(1,1,1) end
                hasLevel = true
            end
        end
    end
    if db.levelDetails and not hasLevel then
        local replacement = levelText(unit, player)
        if replacement then tooltip:AddLine(replacement,1,1,1) end
    end
    if db.unitTarget and not hasTarget then addTarget(tooltip, unit) end
    if db.unitHealth then showHealth(tooltip, unit, player) end
end
