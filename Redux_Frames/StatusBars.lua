local _, addon = ...
-- Fits the XP and reputation bars to the main action bar's border and trades Forever's 20 segments for Retail's 10.
-- Only C-side calls on Blizzard frames and frames of our own: no Blizzard table writes, no Blizzard methods run.
local secret = issecretvalue or function() return false end
-- Edit Mode swaps each system's SetScale for a Lua method that re-anchors the frame; this is the frame's own.
local frameScale = getmetatable(UIParent).__index.SetScale
-- One divider cut from Retail's XP bar frame: a silver line with a soft shadow, sized like Forever's dividers.
local DIVIDER, SEGMENTS = {"Interface/HUD/UIExperienceBar2x", 108 / 2048, 117 / 2048, 205 / 256, 223 / 256}, 10
local overlays, fitted, slices, pending = {}, {}, {}, false

local function containers()
    return StatusTrackingBarManager and StatusTrackingBarManager.barContainers or {}
end

-- Width of the main bar's border art in UIParent units, or nil when it isn't drawn.
local function borderWidth()
    local art = MainActionBar and MainActionBar.BorderArt
    if not (art and art:IsShown()) then return end
    local width = art:GetWidth()
    if secret(width) or width <= 0 then return end
    return width * art:GetScale() * MainActionBar:GetEffectiveScale() / UIParent:GetEffectiveScale()
end

-- Scaling keeps Blizzard's own sizing, dividers and ticks intact. Only a bar already close to the border's width
-- is fitted, such as Edit Mode's narrowest bar under the main bar.
local function fit(container, target)
    local width, scale = container:GetWidth(), 1
    if target and not secret(width) and width > 0 then
        local ratio = target * UIParent:GetEffectiveScale() / (width * container:GetParent():GetEffectiveScale())
        if ratio > 0.85 and ratio < 1.15 then scale = ratio end
    end
    if scale == 1 and not fitted[container] then return end
    if InCombatLockdown() and container:IsProtected() then pending = true; return end
    fitted[container] = scale ~= 1 or nil
    frameScale(container, scale)
end

local function placeDividers(overlay)
    local width = overlay:GetWidth()
    if secret(width) or width <= 0 then return end
    for i, divider in ipairs(overlay.dividers) do
        divider:SetPoint("CENTER", overlay, "LEFT", width * i / SEGMENTS, 0)
    end
end

local function overlay(container)
    local frame = overlays[container]
    if frame then return frame end
    frame = CreateFrame("Frame", nil, container)
    frame:SetAllPoints()
    frame.dividers = {}
    for i = 1, SEGMENTS - 1 do
        local divider = frame:CreateTexture(nil, "OVERLAY")
        divider:SetTexture(DIVIDER[1])
        divider:SetTexCoord(DIVIDER[2], DIVIDER[3], DIVIDER[4], DIVIDER[5])
        divider:SetSize(5, 10)
        frame.dividers[i] = divider
    end
    frame:SetScript("OnSizeChanged", placeDividers)
    overlays[container] = frame
    placeDividers(frame)
    return frame
end

local function fadeDividers(container)
    local pool, alpha = container.HorizontalDividersPool, addon.db.retailDividers and 0 or 1
    if pool and pool.EnumerateActive then
        for divider in pool:EnumerateActive() do divider:SetAlpha(alpha) end
    end
end

-- Forever's frame and background art are drawn for its full-width bar, so a narrow bar squeezes their bevelled
-- ends into ovals. Three slices of the same art keep each end square to its height and stretch only the middle.
-- The original is hidden rather than faded: its squeezed ends showed through as dark corners. No Blizzard code
-- shows or hides these textures.
local function slice(region, on)
    if not region then return end
    local parts = slices[region]
    local atlas = on and region:GetAtlas()
    local info = atlas and C_Texture.GetAtlasInfo(atlas)
    local width, height = region:GetWidth(), region:GetHeight()
    local squeezed = info and not info.tilesHorizontally and info.width > 0 and info.height > 0
        and not secret(width) and not secret(height) and width > 2 * height and width < info.width * 0.85
    if not squeezed then
        if parts then
            region:Show()
            for _, part in ipairs(parts) do part:Hide() end
        end
        return
    end
    if not parts then
        local layer, sublevel = region:GetDrawLayer()
        parts = {}
        for i = 1, 3 do parts[i] = region:GetParent():CreateTexture(nil, layer, nil, sublevel) end
        slices[region] = parts
    end
    local left, right = info.leftTexCoord, info.rightTexCoord
    local cap = (right - left) * info.height / info.width
    local cuts = {left, left + cap, right - cap, right}
    for i, part in ipairs(parts) do
        part:SetTexture(info.file or info.filename)
        part:SetTexCoord(cuts[i], cuts[i + 1], info.topTexCoord, info.bottomTexCoord)
        part:SetVertexColor(region:GetVertexColor())
        part:ClearAllPoints()
        part:Show()
    end
    parts[1]:SetPoint("TOPLEFT", region)
    parts[1]:SetPoint("BOTTOMLEFT", region)
    parts[1]:SetWidth(height)
    parts[3]:SetPoint("TOPRIGHT", region)
    parts[3]:SetPoint("BOTTOMRIGHT", region)
    parts[3]:SetWidth(height)
    parts[2]:SetPoint("TOPLEFT", parts[1], "TOPRIGHT")
    parts[2]:SetPoint("BOTTOMRIGHT", parts[3], "BOTTOMLEFT")
    region:Hide()
end

function addon.UpdateStatusBars()
    pending = false
    local target = addon.db.retailBars and borderWidth()
    for _, container in ipairs(containers()) do
        fit(container, target)
        slice(container.BarFrameTexture, addon.db.retailBars)
        for _, bar in pairs(container.bars or {}) do
            slice(bar.StatusBar and bar.StatusBar.Background, addon.db.retailBars)
        end
        fadeDividers(container)
        if addon.db.retailDividers then
            overlay(container):Show()
        elseif overlays[container] then
            overlays[container]:Hide()
        end
    end
end

-- How far the border's center sits from the main bar's center, in UIParent units, so the layout can center the
-- status bars under it. Forever's border reaches 6 past the left button and 4 past the right one.
function addon.BorderShift()
    local art = MainActionBar and MainActionBar.BorderArt
    local x, center = art and art:GetCenter(), MainActionBar and MainActionBar:GetCenter()
    if not x or secret(x) or not center or secret(center) then return -1 end
    return (x * art:GetScale() - center) * MainActionBar:GetEffectiveScale() / UIParent:GetEffectiveScale()
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function()
    if pending then addon.UpdateStatusBars() end
end)

function addon.InitializeStatusBars()
    if not (StatusTrackingBarManager and MainActionBar) then return end
    for _, container in ipairs(containers()) do
        if container.UpdateDividers then hooksecurefunc(container, "UpdateDividers", fadeDividers) end
    end
    -- Edit Mode resizes the status bars through the manager; the border changes with the main bar's grid and scale.
    hooksecurefunc(StatusTrackingBarManager, "CheckForLayoutChange", addon.UpdateStatusBars)
    for _, method in ipairs({"UpdateGridLayout", "EditModeSetScale", "UpdateSystemSettingHideBarArt"}) do
        if MainActionBar[method] then hooksecurefunc(MainActionBar, method, addon.UpdateStatusBars) end
    end
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    addon.UpdateStatusBars()
end
