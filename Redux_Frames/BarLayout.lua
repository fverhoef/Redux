local _, addon = ...
local secret = issecretvalue or function() return false end
local NAME, BASE, GAP, MARGIN = "Redux Retail", 45, 5, 15
local STACK = {"MainActionBar", "MultiBarBottomLeft", "MultiBarBottomRight", "StanceBar", "PetActionBar",
    "PossessActionBar", "MainMenuBarVehicleLeaveButton", "MultiCastActionBarFrame", "ExtraAbilityContainer"}
local baseY, pending

local function message(text)
    print("|cffb8c8d1Redux: Frames|r " .. text)
end

local function width(name, fallback)
    local frame = _G[name]
    local value = frame and frame:GetWidth()
    return value and not secret(value) and value > 0 and value or fallback
end

local function find(layout, system, index)
    for _, info in ipairs(system and layout.systems or {}) do
        if info.system == system and (index == nil or info.systemIndex == index) then return info end
    end
end

-- Everything except the bags anchors to UIParent: snapping to a bar that later hides makes Edit Mode
-- rewrite the anchor and flag the layout as changed.
local function arrange(layout)
    local system, bars = Enum.EditModeSystem, Enum.EditModeActionBarSystemIndices
    local A, M, B = Enum.EditModeActionBarSetting, Enum.EditModeMicroMenuSetting, Enum.EditModeBagsSetting
    local shape = {[A.Orientation] = Enum.ActionBarOrientation.Horizontal, [A.NumRows] = 1,
        [A.NumIcons] = 12, [A.IconSize] = 5, [A.IconPadding] = 2}
    local function place(id, index, point, relativeTo, relativePoint, x, y, settings)
        local info = find(layout, id, index)
        if not info then return end
        info.anchorInfo = {point = point, relativeTo = relativeTo, relativePoint = relativePoint, offsetX = x, offsetY = y}
        info.anchorInfo2 = nil
        info.isInDefaultPosition = false
        for _, entry in ipairs(info.settings) do
            if settings and settings[entry.setting] ~= nil then entry.value = settings[entry.setting] end
        end
    end

    local button = width("ActionButton1", 45)
    local half, top = (12 * button + 22) / 2, BASE + button
    place(system.ActionBar, bars.MainBar, "BOTTOM", "UIParent", "BOTTOM", 0, BASE, shape)
    for _, bar in ipairs({{bars.Bar2, "MultiBarBottomLeft"}, {bars.Bar3, "MultiBarBottomRight"}}) do
        place(system.ActionBar, bar[1], "BOTTOM", "UIParent", "BOTTOM", 0, top + GAP, shape)
        if _G[bar[2]] and _G[bar[2]]:IsShown() then top = top + GAP + width(bar[2] .. "Button1", button) end
    end

    local cap, capY = Enum.EditModeMainActionBarEndCapSystemIndices, BASE + button / 2 + 5
    local shown = {[Enum.EditModeMainActionBarEndCapSetting.Hidden] = 0}
    place(system.MainActionBarEndCap, cap.EndCapLeft, "RIGHT", "UIParent", "BOTTOM", 30 - half, capY, shown)
    place(system.MainActionBarEndCap, cap.EndCapRight, "LEFT", "UIParent", "BOTTOM", half - 30, capY, shown)

    local row = top + GAP
    local small = math.max(width("StanceButton1", 30), width("PetActionButton1", 30))
    place(system.ActionBar, bars.StanceBar, "BOTTOMLEFT", "UIParent", "BOTTOM", -half, row)
    place(system.ActionBar, bars.PossessActionBar, "BOTTOMLEFT", "UIParent", "BOTTOM", -half, row)
    place(system.TotemActionBar, nil, "BOTTOMLEFT", "UIParent", "BOTTOM", -half, row)
    place(system.ActionBar, bars.PetActionBar, "BOTTOMRIGHT", "UIParent", "BOTTOM", half, row)
    place(system.VehicleLeaveButton, nil, "BOTTOMRIGHT", "UIParent", "BOTTOM", half, row + small + GAP)
    -- The extra action button is the only protected frame in the bottom container; moving it out lets the
    -- container be lifted in combat.
    local extra = find(layout, system.ExtraAbilities)
    if extra and extra.isInDefaultPosition then
        place(system.ExtraAbilities, nil, "BOTTOM", "UIParent", "BOTTOM", 0, row + small + MARGIN)
    end

    -- The narrowest status bars, centered under the main bar's border; the Retail bar style scales them to its width.
    local status, narrow = Enum.EditModeStatusTrackingBarSystemIndices, {[Enum.EditModeStatusTrackingBarSetting.Size] = 0}
    local shift = addon.BorderShift()
    place(system.StatusTrackingBar, status.StatusTrackingBar1, "BOTTOM", "UIParent", "BOTTOM", shift, 17, narrow)
    place(system.StatusTrackingBar, status.StatusTrackingBar2, "BOTTOM", "UIParent", "BOTTOM", shift, 0, narrow)
    place(system.MicroMenu, nil, "BOTTOMRIGHT", "UIParent", "BOTTOMRIGHT", -6, 6,
        {[M.Orientation] = Enum.MicroMenuOrientation.Horizontal, [M.Size] = 6})
    place(system.Bags, nil, "BOTTOMRIGHT", "MicroMenuContainer", "TOPRIGHT", 0, 4,
        {[B.Orientation] = Enum.BagsOrientation.Horizontal, [B.Direction] = Enum.BagsDirection.Left, [B.Size] = 5})
end

function addon.ApplyRetailLayout()
    if InCombatLockdown() then return message("Leave combat before applying the retail bar layout.") end
    if EditModeManagerFrame:IsEditModeActive() then return message("Close Edit Mode before applying the retail bar layout.") end
    local saved = C_EditMode.GetLayouts()
    if not saved or not saved.layouts then return end

    -- Mirror Blizzard's own save: presets first, then account and character layouts.
    local Type = Enum.EditModeLayoutType
    local layouts = EditModePresetLayoutManager:GetCopyOfPresetLayouts()
    local presets, counts = #layouts, {[Type.Account] = 0, [Type.Character] = 0}
    for _, layout in ipairs(saved.layouts) do
        table.insert(layouts, layout)
        counts[layout.layoutType] = (counts[layout.layoutType] or 0) + 1
    end
    local info = {activeLayout = saved.activeLayout, layouts = layouts}
    local index, added = info.activeLayout
    local target = layouts[index]
    if not target then return end

    if target.layoutType == Type.Preset then
        for i, layout in ipairs(layouts) do
            if layout.layoutType ~= Type.Preset and layout.layoutName == NAME then index, target = i, layout end
        end
    end
    if target.layoutType == Type.Preset then
        local max = Constants.EditModeConsts.EditModeMaxLayoutsPerType
        local layoutType = counts[Type.Account] < max and Type.Account or counts[Type.Character] < max and Type.Character
        if not layoutType then return message("Edit Mode has no free layout slots. Delete a layout, or select one of yours to restyle it.") end
        target = CopyTable(target)
        target.layoutType, target.layoutName = layoutType, NAME
        index = presets
        for i, layout in ipairs(layouts) do
            if layout.layoutType == layoutType or (layoutType == Type.Character and layout.layoutType == Type.Account) then index = i end
        end
        index, added = index + 1, true
        table.insert(layouts, index, target)
    end

    arrange(target)
    addon.db.retailBars = true
    addon.db.endCaps = "faction"
    C_EditMode.SaveLayouts(info)
    -- These fire EDIT_MODE_LAYOUTS_UPDATED; the reload right after keeps that from running tainted.
    if added then
        C_EditMode.OnLayoutAdded(index, true, false)
    elseif index ~= info.activeLayout then
        C_EditMode.SetActiveLayout(index)
    end
    ReloadUI()
end

local function stackTop()
    local scale, center, half = UIParent:GetEffectiveScale(), UIParent:GetWidth() / 2, 573 / 2
    local top
    for _, name in ipairs(STACK) do
        local frame, left, bottom, w, h = _G[name]
        if frame and frame:IsVisible() then left, bottom, w, h = frame:GetRect() end
        if left and not secret(left) then
            local ratio = frame:GetEffectiveScale() / scale
            left, bottom, w, h = left * ratio, bottom * ratio, w * ratio, h * ratio
            if left < center + half and left + w > center - half and bottom < UIParent:GetHeight() / 2 then
                top = math.max(top or 0, bottom + h)
            end
        end
    end
    return top
end

-- Blizzard drops the cast bar, loot rolls and friends to the screen bottom once the bottom bars leave
-- their default spots. Only C-side anchoring happens here, never on a protected frame in combat.
local function lift()
    local container = BottomManagedFrameContainer
    if not container or not baseY then return end
    if InCombatLockdown() and container:IsProtected() then pending = true; return end
    pending = false
    local y = baseY
    if addon.db.retailBars and baseY <= 0 then
        local top = stackTop()
        if top then y = math.max(baseY, top + MARGIN) end
    end
    local _, _, _, _, current = container:GetPoint(1)
    if current == y then return end
    container:ClearAllPoints()
    container:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, y)
end
addon.LiftBottomFrames = lift

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function()
    if not events.hooked then
        events.hooked = true
        ExtraAbilityContainer:HookScript("OnShow", lift)
        ExtraAbilityContainer:HookScript("OnHide", lift)
    end
    if pending then lift() end
end)

function addon.InitializeBarLayout()
    hooksecurefunc("ManageFramePositions", function()
        local _, _, _, _, y = BottomManagedFrameContainer:GetPoint(1)
        baseY = y and not secret(y) and y or nil
        lift()
    end)
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    if not InCombatLockdown() then events:GetScript("OnEvent")() end
end
