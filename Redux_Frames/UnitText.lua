local _, addon = ...
local secret = issecretvalue or function() return false end
local states = {}
local byUnit = {}
local plates = {}
local events = CreateFrame("Frame")

addon.textChoices = {
    {"off", "Game default"}, {"current", "Current"}, {"max", "Maximum"}, {"percent", "Percentage"},
    {"currentMax", "Current / maximum"}, {"both", "Current (percentage)"},
    {"all", "Current / maximum (percentage)"},
}
-- The third field is the direction of the unrotated Blizzard atlas.
addon.indicators = {
    {"off", "None"}, {"shop-header-arrow-hover", "Shop arrow", "left"},
    {"common-icon-forwardarrow", "Forward arrow", "right"},
    {"CovenantSanctum-Renown-Arrow", "Renown arrow", "left"},
    {"CovenantSanctum-Renown-DoubleArrow", "Renown double arrow", "left"},
    {"CovenantSanctum-Renown-DoubleArrow-Hover", "Bright double arrow", "left"},
    {"gearupdate-arrow-bullet-point", "Gear arrow", "right"},
    {"pvptalents-selectedarrow", "PvP arrow", "right"},
    {"wowlabs-spectatecycling-arrowright", "Spectator arrow", "right"},
}

local function valueText(unit, power, mode)
    if mode == "off" then return end
    local current, maximum, percent
    if power then
        local kind = UnitPowerType(unit)
        if secret(kind) then kind = nil end
        current, maximum = UnitPower(unit, kind), UnitPowerMax(unit, kind)
        if not secret(maximum) and maximum == 0 then return end
        if mode == "percent" or mode == "both" or mode == "all" then
            percent = UnitPowerPercent(unit, kind, false, CurveConstants.ScaleTo100)
        end
    else
        current, maximum = UnitHealth(unit), UnitHealthMax(unit)
        if mode == "percent" or mode == "both" or mode == "all" then
            percent = UnitHealthPercent(unit, false, CurveConstants.ScaleTo100)
        end
    end
    if mode == "current" then return AbbreviateNumbers(current) end
    if mode == "max" then return AbbreviateNumbers(maximum) end
    if mode == "percent" then return string.format("%.0f%%", percent) end
    if mode == "currentMax" then return string.format("%s / %s", AbbreviateNumbers(current), AbbreviateNumbers(maximum)) end
    if mode == "both" then return string.format("%s (%.0f%%)", AbbreviateNumbers(current), percent) end
    return string.format("%s / %s (%.0f%%)", AbbreviateNumbers(current), AbbreviateNumbers(maximum), percent)
end

local function restore(state)
    if state.label then state.label:Hide() end
    for region, alpha in pairs(state.muted) do
        region:SetAlpha(alpha)
        state.muted[region] = nil
    end
end

local function draw(bar, value, extra, nativeStatus, above)
    if not bar or bar:IsForbidden() then return end
    local state = states[bar]
    if not secret(value) and value == nil then
        if state then restore(state) end
        return
    end
    if not state then
        local label = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall", 7)
        label:SetShadowColor(0, 0, 0, 0.9)
        label:SetShadowOffset(1, -1)
        state = {label=label, muted={}}
        states[bar] = state
    end
    if not state.anchored or state.above ~= above then
        state.label:ClearAllPoints()
        if above then state.label:SetPoint("BOTTOM", above, "TOP", 0, 2)
        else state.label:SetPoint("CENTER") end
        state.anchored, state.above = true, above
    end
    local function mute(region)
        if region and region.SetAlpha and state.muted[region] == nil then
            state.muted[region] = region:GetAlpha()
            region:SetAlpha(0)
        end
    end
    mute(bar.TextString)
    mute(bar.Text)
    mute(bar.LeftText)
    mute(bar.RightText)
    mute(nativeStatus)
    if secret(extra) or extra ~= nil then
        state.label:SetFormattedText("%s   %s", value, extra)
    else
        state.label:SetText(value)
    end
    state.label:Show()
end

local function frameBars(frame)
    local content = frame.PlayerFrameContent or frame.TargetFrameContent
    local main = content and (content.PlayerFrameContentMain or content.TargetFrameContentMain) or frame
    local container = main.HealthBarsContainer
    local health = container and (container.HealthBar or container.healthBar) or main.healthBar or main.HealthBar or frame.healthbar
    local power = main.ManaBarArea and main.ManaBarArea.ManaBar or main.ManaBar or main.manaBar or main.powerBar or frame.manabar
    if frame == PetFrame then health, power = health or PetFrameHealthBar, power or PetFrameManaBar end
    return health, power
end

local function paint(frame, unit, plate)
    if frame:IsForbidden() then return end
    local health, power = frameBars(frame)
    local db = addon.db
    local exists = UnitExists(unit)
    local dead = UnitIsDeadOrGhost(unit)
    if secret(exists) or not exists or secret(dead) or dead then
        draw(health); draw(power); if plate then draw(frame) end
        return
    end
    local h = valueText(unit, false, plate and db.plateHealth or db.unitHealth)
    local p = valueText(unit, true, plate and db.platePower or db.unitPower)
    local above, host = nil, health
    if plate and frame.name and health then
        if not health:IsShown() then
            draw(health)
            host, above = frame, frame.name
        elseif NamePlateSetupOptions and NamePlateConstants and NamePlateConstants.NAME_ANCHOR_STYLES
            and NamePlateSetupOptions.unitNameAnchorStyle == NamePlateConstants.NAME_ANCHOR_STYLES.InsideHealthBar then
            above = health
        end
        if host ~= frame then draw(frame) end
    end
    if not power or not power:IsShown() then
        draw(power)
        if secret(p) or p ~= nil then p = string.format("Pwr %s", p) end
        if not secret(h) and h == nil then h, p = p, nil end
        draw(host, h, p, frame.statusText, above)
    else
        draw(host, h, nil, frame.statusText, above)
        draw(power, p)
    end
end

local markerPairs = {}
local marks
local function targetMarker()
    if marks then marks.left:Hide(); marks.right:Hide() end
    local atlas = addon.db.indicator
    if atlas == "off" then return end
    local plate = C_NamePlate.GetNamePlateForUnit("target")
    local frame = plate and not plate:IsForbidden() and plate.UnitFrame
    if not frame or frame:IsForbidden() then return end
    local bar = frameBars(frame)
    if not bar or bar:IsForbidden() then return end
    local anchor = bar
    if not bar:IsShown() and frame.name then bar, anchor = frame, frame.name end
    if not marks or marks.parent ~= bar then
        -- Keep each pair with its plate as Blizzard recycles frames.
        local pair = markerPairs[bar]
        if not pair then
            pair = {parent = bar, left = bar:CreateTexture(nil, "OVERLAY"), right = bar:CreateTexture(nil, "OVERLAY")}
            markerPairs[bar] = pair
        end
        marks = pair
    end
    local direction
    for _, entry in ipairs(addon.indicators) do if entry[1] == atlas then direction = entry[3]; break end end
    if not direction or not C_Texture.GetAtlasInfo(atlas) then return end
    for _, marker in ipairs({marks.left, marks.right}) do
        marker:SetAtlas(atlas)
        marker:SetSize(18,18)
        marker:ClearAllPoints()
    end
    marks.left:SetPoint("RIGHT",anchor,"LEFT",-2,0)
    marks.right:SetPoint("LEFT",anchor,"RIGHT",2,0)
    marks.left:SetRotation(direction == "right" and 0 or math.pi)
    marks.right:SetRotation(direction == "right" and math.pi or 0)
    marks.left:Show()
    marks.right:Show()
end

local function addFrame(frame, token)
    if not frame or frame:IsForbidden() then return end
    local unit = frame.displayedUnit or frame.unit or token
    if secret(unit) or type(unit) ~= "string" then return end
    byUnit[unit] = byUnit[unit] or {}
    byUnit[unit][frame] = true
    paint(frame,unit,false)
end

function addon.RefreshUnits()
    for _, state in pairs(states) do restore(state) end
    wipe(byUnit)
    addFrame(PlayerFrame,"player"); addFrame(TargetFrame,"target"); addFrame(FocusFrame,"focus"); addFrame(PetFrame,"pet")
    addFrame(TargetFrameToT,"targettarget"); addFrame(FocusFrameToT,"focustarget")
    for i=1, MAX_BOSS_FRAMES or 5 do addFrame(_G["Boss"..i.."TargetFrame"],"boss"..i) end
    if PartyFrame and PartyFrame.PartyMemberFramePool then
        for member in PartyFrame.PartyMemberFramePool:EnumerateActive() do addFrame(member) end
    end
    for i=1,4 do
        addFrame(PartyFrame and PartyFrame["MemberFrame"..i] or _G["PartyMemberFrame"..i],"party"..i)
        addFrame(_G["CompactPartyFrameMember"..i])
    end
    if CompactRaidFrameContainer and CompactRaidFrameContainer.frameUpdateList then
        CompactRaidFrameContainer:ApplyToFrames("all", addFrame)
    end
    for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
        if not plate:IsForbidden() and plate.UnitFrame and not plate.UnitFrame:IsForbidden() then
            local token = plate.namePlateUnitToken or plate.UnitFrame.unit
            if not secret(token) and type(token) == "string" then plates[token] = plate.UnitFrame end
        end
    end
    for unit, frame in pairs(plates) do paint(frame,unit,true) end
    targetMarker()
end

function addon.InitializeUnits()
    for _, event in ipairs({"PLAYER_ENTERING_WORLD","PLAYER_TARGET_CHANGED","PLAYER_FOCUS_CHANGED","GROUP_ROSTER_UPDATE",
        "UNIT_ENTERED_VEHICLE","UNIT_EXITED_VEHICLE","UNIT_PET","UNIT_TARGET","INSTANCE_ENCOUNTER_ENGAGE_UNIT","NAME_PLATE_UNIT_ADDED","NAME_PLATE_UNIT_REMOVED",
        "UNIT_FLAGS","UNIT_HEALTH","UNIT_MAXHEALTH","UNIT_POWER_UPDATE","UNIT_MAXPOWER","UNIT_DISPLAYPOWER"}) do
        events:RegisterEvent(event)
    end
    events:SetScript("OnEvent",function(_,event,unit)
        if event == "NAME_PLATE_UNIT_ADDED" then
            local plate = C_NamePlate.GetNamePlateForUnit(unit)
            if plate and not plate:IsForbidden() and plate.UnitFrame then
                plates[unit] = plate.UnitFrame
                paint(plate.UnitFrame,unit,true)
            end
            targetMarker()
        elseif event == "NAME_PLATE_UNIT_REMOVED" then
            local frame = plates[unit]
            if frame and not frame:IsForbidden() then
                local h,p = frameBars(frame)
                draw(h); draw(p); draw(frame)
            end
            plates[unit] = nil
            targetMarker()
        elseif event == "UNIT_TARGET" then
            if unit == "target" or unit == "focus" then addon.RefreshUnits() end
        elseif event == "UNIT_FLAGS" or event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" or event == "UNIT_POWER_UPDATE"
            or event == "UNIT_MAXPOWER" or event == "UNIT_DISPLAYPOWER" then
            if plates[unit] then paint(plates[unit],unit,true) end
            if byUnit[unit] then
                for frame in pairs(byUnit[unit]) do paint(frame,unit,false) end
            end
        else
            addon.RefreshUnits()
        end
    end)
    addon.RefreshUnits()
end
