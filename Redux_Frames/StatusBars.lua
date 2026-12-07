local _, addon = ...
-- Fits the XP and reputation bars to the main action bar's border, frames them in bronze or Retail's silver, and
-- trades Forever's 20 segments for Retail's 10.
-- Only C-side calls on Blizzard frames and frames of our own: no Blizzard table writes, no Blizzard methods run.
local secret = issecretvalue or function() return false end
-- Edit Mode swaps each system's SetScale for a Lua method that re-anchors the frame; this is the frame's own.
local frameScale = getmetatable(UIParent).__index.SetScale
-- One divider cut from Retail's XP bar frame: a silver line with a soft shadow, sized like Forever's dividers.
local DIVIDER, SEGMENTS = {"Interface/HUD/UIExperienceBar2x", 108 / 2048, 117 / 2048, 205 / 256, 223 / 256}, 10
-- The main action bar's frame, bronze in Forever, 110 art pixels square. Drawn at three quarters of the main bar's
-- size, as the bar is a third as tall as its buttons: an art pixel is PX units, where -2x art has half a unit.
-- In art pixels: the corners' size (left, top, right, bottom), a strip clear of the edges' cracks for stretching,
-- and the band's inner edge.
local BORDER, ART, PX, CORNER, STRIP, BAND = "UI-HUD-ActionBar-Frame", 110, 0.375, {16, 20, 16, 20}, {45, 65}, 10
-- Units from the bronze frame's outer edge to the bar, leaving half a unit of the frame's dark lining inside the band.
local EDGE = BAND * PX + 0.5
-- Forever's bar background and fills leave their top and bottom 2 of 26 rows clear, which the band closes in over.
local CLEAR = 2 / 26
local overlays, fitted, slices, borders, pending = {}, {}, {}, {}, false

local function containers()
    return StatusTrackingBarManager and StatusTrackingBarManager.barContainers or {}
end

-- Every bar in a container shares one size and position.
local function barOf(container)
    local bar = container.bars and container.bars[1]
    return bar and bar.StatusBar or container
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
-- is fitted, such as Edit Mode's narrowest bar under the main bar. The bronze frame's outer edges line up with the
-- main bar's border instead of the container's.
local function fit(container, target, bronze)
    local width, scale = (bronze and barOf(container) or container):GetWidth(), 1
    if target and not secret(width) and width > 0 then
        if bronze then width = width + 2 * EDGE end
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
-- Returns true when the slices stand in for the region, which the caller then hides: fading it left its squeezed
-- ends showing as dark corners. Square ends repeat the art's flat middle instead, at any width: the bronze frame's
-- square inside would show the rounded ends' corners.
local function slice(region, on, square)
    local parts = slices[region]
    local atlas = on and region:GetAtlas()
    local info = atlas and C_Texture.GetAtlasInfo(atlas)
    local width, height = region:GetWidth(), region:GetHeight()
    local squeezed = info and not info.tilesHorizontally and info.width > 0 and info.height > 0
        and not secret(width) and not secret(height) and width > 2 * height
        and (square or width < info.width * 0.85)
    if not squeezed then
        for _, part in ipairs(parts or {}) do part:Hide() end
        return false
    end
    if not parts then
        local layer, sublevel = region:GetDrawLayer()
        parts = {}
        for i = 1, 3 do parts[i] = region:GetParent():CreateTexture(nil, layer, nil, sublevel) end
        slices[region] = parts
    end
    local left, right = info.leftTexCoord, info.rightTexCoord
    local cap = (right - left) * info.height / info.width
    local cuts = square and {left + cap, left + 2 * cap, right - 2 * cap, right - cap} or {left, left + cap, right - cap, right}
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
    return true
end

-- The main bar's frame around the bar, behind it, cut into pieces sized here: on a bar this thin the client's own
-- slicing of the atlas left the band thin and far from the bar. Only the band and its lining are drawn, as the
-- frame's dark inside doubled the bar's own background. Stacked bars share the band between them.
local function frameBorder(container, on)
    local pieces, info = borders[container], on and C_Texture.GetAtlasInfo(BORDER) or nil
    if info and not pieces then
        pieces = {}
        for i = 1, 12 do pieces[i] = container:CreateTexture(nil, "BACKGROUND") end
        borders[container] = pieces
    end
    if not pieces then return end
    for _, piece in ipairs(pieces) do piece:SetShown(info ~= nil) end
    if not info then return end
    local left, top, right, bottom = unpack(CORNER)
    local function u(px) return info.leftTexCoord + (info.rightTexCoord - info.leftTexCoord) * px / ART end
    local function v(px) return info.topTexCoord + (info.bottomTexCoord - info.topTexCoord) * px / ART end
    local bar, n = barOf(container), 0
    local height = bar:GetHeight()
    local clear = not secret(height) and height > 0 and height * CLEAR or 0
    -- The lining reaches one screen pixel under the bar, where its art blends from clear to dark.
    local _, screenHeight = GetPhysicalScreenSize()
    local pixel = screenHeight and screenHeight > 0 and 768 / screenHeight / container:GetEffectiveScale() or 0
    -- Art pixels where the lining ends.
    local line = (EDGE + pixel) / PX
    -- Edges along each axis, as a side of the bar and an offset from it: the band's outer edge, the lining's inner
    -- edge, the corner's inner edge, then the same from the far side.
    local xs = {{"LEFT", -EDGE}, {"LEFT", pixel}, {"LEFT", left * PX - EDGE},
        {"RIGHT", EDGE - right * PX}, {"RIGHT", -pixel}, {"RIGHT", EDGE}}
    local ys = {{"TOP", EDGE - clear}, {"TOP", -clear - pixel}, {"TOP", EDGE - top * PX - clear},
        {"BOTTOM", bottom * PX - EDGE + clear}, {"BOTTOM", clear + pixel}, {"BOTTOM", clear - EDGE}}
    local function place(cols, rows, x0, x1, y0, y1)
        n = n + 1
        local piece = pieces[n]
        piece:SetTexture(info.file or info.filename)
        piece:SetTexCoord(u(cols[1]), u(cols[2]), v(rows[1]), v(rows[2]))
        piece:ClearAllPoints()
        piece:SetPoint("TOPLEFT", bar, ys[y0][1] .. xs[x0][1], xs[x0][2], ys[y0][2])
        piece:SetPoint("BOTTOMRIGHT", bar, ys[y1][1] .. xs[x1][1], xs[x1][2], ys[y1][2])
    end
    -- Art pixels and the edges they span: the top and bottom bands run the full width, corners included, and the
    -- sides fill in between them.
    for _, span in ipairs({{{0, left}, 1, 3}, {STRIP, 3, 4}, {{ART - right, ART}, 4, 6}}) do
        place(span[1], {0, line}, span[2], span[3], 1, 2)
        place(span[1], {ART - line, ART}, span[2], span[3], 5, 6)
    end
    for _, span in ipairs({{{line, top}, 2, 3}, {STRIP, 3, 4}, {{ART - bottom, ART - line}, 4, 5}}) do
        place({0, line}, span[1], 1, 2, span[2], span[3])
        place({ART - line, ART}, span[1], 5, 6, span[2], span[3])
    end
end

-- No Blizzard code shows or hides the frame and background art.
function addon.UpdateStatusBars()
    pending = false
    local db = addon.db
    local target, bronze = db.retailBars and borderWidth(), db.xpBorder == "bronze"
    for _, container in ipairs(containers()) do
        fit(container, target, bronze)
        local art = container.BarFrameTexture
        if art then
            local sliced = slice(art, db.retailBars and not bronze)
            art:SetShown(not (sliced or bronze))
        end
        frameBorder(container, bronze)
        for _, bar in pairs(container.bars or {}) do
            local background = bar.StatusBar and bar.StatusBar.Background
            if background then background:SetShown(not slice(background, db.retailBars or bronze, bronze)) end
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
