local _, addon = ...
local watcher = CreateFrame("Frame")
local rows = {}
local pending = false
local secret = issecretvalue or function() return false end
local class = select(2, UnitClass("player"))

local function hide(plate)
    local row = rows[plate]
    if row then row:Hide() end
end

local function createRow(plate, frame)
    local row = CreateFrame("Frame", nil, plate)
    row:SetSize(116, 20)
    row:SetFrameLevel(frame:GetFrameLevel() + 8)
    row:EnableMouse(false)
    row.icons = {}
    for i = 1, 5 do
        local icon = row:CreateTexture(nil, "ARTWORK")
        icon:SetSize(32, 32)
        icon:SetPoint("CENTER", row, "LEFT", 10 + (i - 1) * 24, 0)
        icon:SetTexture("Interface\\AddOns\\Redux_Frames\\ComboPoints")
        row.icons[i] = icon
    end
    rows[plate] = row
    return row
end

local function paint(plate, unit, eligible)
    local frame = plate.UnitFrame
    if not eligible or not frame or frame:IsForbidden() then hide(plate); return end
    local enemy = UnitCanAttack("player", unit)
    if secret(enemy) or not enemy then hide(plate); return end
    local points = GetComboPoints("player", unit)
    if secret(points) or not points or points <= 0 then hide(plate); return end

    local row = rows[plate] or createRow(plate, frame)
    row.unit = unit
    local bar = frame.healthBar or (frame.HealthBarsContainer and frame.HealthBarsContainer.healthBar)
    local anchor = bar and bar:IsShown() and bar or frame.name or frame
    local placement = addon.db.comboPosition
    if anchor ~= row.anchor or placement ~= row.placement then
        row:ClearAllPoints()
        local below = placement == "below"
        row:SetPoint(below and "TOP" or "BOTTOM", anchor, below and "BOTTOM" or "TOP", 0, below and -12 or 12)
        row.anchor, row.placement = anchor, placement
    end
    if row.points ~= points then
        local top = class == "DRUID" and 0.5 or 0
        for i, icon in ipairs(row.icons) do
            local left = i <= points and 0.5 or 0
            icon:SetTexCoord(left, left + 0.5, top, top + 0.5)
        end
        row.points = points
    end
    row:Show()
end

local function refresh()
    pending = false
    if addon.db.comboPosition == "off" then return end
    local power = UnitPowerType("player")
    local eligible = class == "ROGUE" or (not secret(power) and power == Enum.PowerType.Energy)
    for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
        if not plate:IsForbidden() then
            local unit = plate.namePlateUnitToken
            if plate.GetUnit then unit = plate:GetUnit() end
            if not secret(unit) and type(unit) == "string" then paint(plate, unit, eligible)
            else hide(plate) end
        end
    end
end

watcher:SetScript("OnEvent", function(_, event, unit, power)
    if event == "UNIT_POWER_UPDATE" and power ~= "COMBO_POINTS" then return end
    if event == "NAME_PLATE_UNIT_REMOVED" then
        for plate, row in pairs(rows) do
            if row.unit == unit then row:Hide(); row.unit = nil end
        end
    end
    if not pending then pending = true; C_Timer.After(0, refresh) end
end)

function addon.UpdateComboPoints()
    watcher:UnregisterAllEvents()
    for _, row in pairs(rows) do row:Hide() end
    if addon.db.comboPosition == "off" or (class ~= "ROGUE" and class ~= "DRUID") then return end
    for _, event in ipairs({"PLAYER_ENTERING_WORLD", "PLAYER_TARGET_CHANGED", "COMBO_TARGET_CHANGED",
        "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "UPDATE_SHAPESHIFT_FORM"}) do
        watcher:RegisterEvent(event)
    end
    watcher:RegisterUnitEvent("UNIT_POWER_UPDATE", "player")
    refresh()
end
