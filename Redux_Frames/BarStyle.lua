local _, addon = ...
-- Retail's art ships in Forever's client under Retail's file paths, but Forever points the shared atlas names
-- (end caps, micro menu) at its own bronze art, so those files are drawn by coordinates here. The round bag
-- atlases still point at Retail's art. Only C-side texture calls and secure post-hooks: no Blizzard table writes.
local MICRO_FILE, CAP_FILE = "Interface/HUD/UIMicroMenu2x", "Interface/HUD/UIActionBar2x"
local CLAMP = "CLAMPTOBLACKADDITIVE"
local MICRO = {"CharacterMicroButton", "ProfessionMicroButton", "PlayerSpellsMicroButton", "SpellbookMicroButton",
    "TalentMicroButton", "AchievementMicroButton", "LegacyMicroButton", "QuestLogMicroButton", "HousingMicroButton",
    "GuildMicroButton", "LFDMicroButton", "CollectionsMicroButton", "EJMicroButton", "HelpMicroButton",
    "StoreMicroButton", "MainMenuMicroButton"}
local BAGS = {"MainMenuBarBackpackButton", "CharacterBag0Slot", "CharacterBag1Slot", "CharacterBag2Slot",
    "CharacterBag3Slot", "CharacterReagentBag0Slot", "KeyRingButton"}
local STATES = {SetNormalAtlas = "GetNormalTexture", SetPushedAtlas = "GetPushedTexture",
    SetDisabledAtlas = "GetDisabledTexture", SetHighlightAtlas = "GetHighlightTexture"}
-- Micro button regions Blizzard sets once from XML; true when the XML sizes them from the atlas.
local PARTS = {Background = true, PushedBackground = true, Shadow = true, PushedShadow = true,
    FlashBorder = false, FlashContent = false, PortraitMask = false}

-- Lower-case atlas name -> {file, left, right, top, bottom, width, height}.
local ART = {
    ["ui-hud-actionbar-gryphon-left"] = {CAP_FILE, 0.00195312, 0.697266, 0.102051, 0.265137, 104.5, 98},
    ["ui-hud-actionbar-gryphon-right"] = {CAP_FILE, 0.00195312, 0.697266, 0.266113, 0.429199, 104.5, 98},
    ["ui-hud-actionbar-wyvern-left"] = {CAP_FILE, 0.00195312, 0.697266, 0.430176, 0.593262, 104.5, 98},
    ["ui-hud-actionbar-wyvern-right"] = {CAP_FILE, 0.00195312, 0.697266, 0.594238, 0.757324, 104.5, 98},
    ["ui-hud-micromenu-communities-icon-notification"] = {MICRO_FILE, 0.838867, 0.875977, 0.00195312, 0.0761719, 19, 19},
    ["ui-hud-micromenu-portrait-mask"] = {"Interface/HUD/UIMicroMenuPortraitMask2x", 0, 1, 0, 1, 32, 64},
}
-- UIMicroMenu2x is a grid of 64x82 cells; each icon lists its Disabled, Down, Mouseover and Up cells as column, row.
local ICONS = {
    Achievements = {0,0, 0,1, 0,2, 0,3},
    AdventureGuide = {0,4, 0,5, 1,0, 1,1},
    Collections = {1,4, 1,5, 2,0, 2,1},
    GameMenu = {2,2, 2,3, 2,4, 2,5},
    Groupfinder = {3,0, 3,1, 3,2, 3,3},
    GuildCommunities = {3,4, 3,5, 4,4, 4,5},
    ["GuildCommunities-GuildColor"] = {4,0, 4,1, 4,2, 4,3},
    Housing = {5,1, 5,2, 5,3, 5,4},
    Professions = {6,1, 6,2, 6,3, 6,4},
    Questlog = {6,5, 7,0, 7,1, 7,2},
    Shop = {7,3, 7,5, 7,4, 8,0},
    SpecTalents = {8,1, 8,2, 8,3, 8,4},
    SpellbookAbilities = {8,5, 9,0, 9,1, 9,2},
}
ICONS.Legacy = ICONS.Achievements -- Forever's legacy button takes the achievements slot and has no Retail icon
local function cell(name, column, row)
    local left, top = (1 + 66 * column) / 1024, (1 + 84 * row) / 512
    ART[("ui-hud-micromenu-" .. name):lower()] = {MICRO_FILE, left, left + 64 / 1024, top, top + 82 / 512, 32, 41}
end
for name, cells in pairs(ICONS) do
    for i, state in ipairs({"Disabled", "Down", "Mouseover", "Up"}) do cell(name .. "-" .. state, cells[2*i-1], cells[2*i]) end
end
for name, at in pairs({["ButtonBG-Down"] = {1,2}, ["ButtonBG-Up"] = {1,3}, Highlightalert = {5,0},
    ["Portrait-Down"] = {5,5}, ["Portrait-Shadow"] = {6,0}, ["StreamDLGreen-Down"] = {9,3}, ["StreamDLGreen-Up"] = {9,4},
    ["StreamDLRed-Down"] = {9,5}, ["StreamDLRed-Up"] = {10,0}, ["StreamDLYellow-Down"] = {11,0}, ["StreamDLYellow-Up"] = {12,0}}) do
    cell(name, at[1], at[2])
end

local replaced = {} -- region -> the atlas it showed before it was repainted

local function paint(region, atlas, sized, key)
    local art = ART[(key or atlas or ""):lower()]
    replaced[region] = art and atlas or nil
    if not art then return end
    region:SetTexture(art[1], CLAMP, CLAMP)
    region:SetTexCoord(art[2], art[3], art[4], art[5])
    if sized then region:SetSize(art[6], art[7]) end
end

local function unpaint(region, sized)
    local atlas = replaced[region]
    if not atlas then return end
    replaced[region] = nil
    region:SetAtlas(atlas, sized)
end

local function repaint(region, on, sized, key)
    if not region then return end
    if on then paint(region, region:GetAtlas() or replaced[region], sized, key) else unpaint(region, sized) end
end

local function styleMicro(button, on)
    for _, getter in pairs(STATES) do repaint(button[getter](button), on) end
    for key, sized in pairs(PARTS) do repaint(button[key], on, sized) end
    repaint(button.NotificationOverlay and button.NotificationOverlay:GetRegions(), on)
end

local function styleCaps()
    local caps = MainActionBar and MainActionBar.EndCaps
    if not caps then return end
    local kind = addon.db.endCaps
    if kind == "faction" then kind = UnitFactionGroup("player") == "Horde" and "Wyvern" or "Gryphon" end
    if kind ~= "Gryphon" and kind ~= "Wyvern" then kind = nil end
    for side, frame in pairs({Left = caps.LeftEndCap, Right = caps.RightEndCap}) do
        local texture = frame and frame.Texture
        if texture and (kind or replaced[texture]) then
            texture:ClearAllPoints()
            if kind then
                repaint(texture, true, true, ("ui-hud-actionbar-%s-%s"):format(kind, side))
                -- Retail tucks the cap 9px over the bar's edge and 22px below it.
                local point = side == "Left" and "BOTTOMRIGHT" or "BOTTOMLEFT"
                texture:SetPoint(point, frame, point, side == "Left" and -21 or 22, -2)
            else
                unpaint(texture)
                texture:SetAllPoints(frame)
            end
        end
    end
end

local masks, styled = {}, {}
local function maskable(button)
    local regions = {}
    for _, key in ipairs({"icon", "searchOverlay", "ItemContextOverlay"}) do
        if button[key] then table.insert(regions, button[key]) end
    end
    return regions
end

local function styleBag(button)
    local normal, size = button:GetNormalTexture(), math.min(button:GetSize())
    if not normal or size <= 0 then return end
    local shapes = {normal, button:GetPushedTexture(), button:GetHighlightTexture(), button.SlotHighlightTexture}
    if not addon.db.retailBars then
        if not styled[button] then return end
        styled[button] = nil
        for _, region in ipairs(maskable(button)) do region:RemoveMaskTexture(masks[button]) end
        button.icon:SetAlpha(1)
        button:SetScale(1)
        for _, region in ipairs(shapes) do region:ClearAllPoints() end
        button.SlotHighlightTexture:SetAllPoints()
        return button:UpdateTextures()
    end

    local backpack = button == MainMenuBarBackpackButton
    local ring, empty, glow = "bag-border", "bag-border-empty", "bag-border-highlight"
    if backpack then
        ring, empty, glow = "bag-main", "bag-main", "bag-main-highlight"
    elseif button == CharacterReagentBag0Slot then
        ring, empty = "bag-reagent-border", "bag-reagent-border-empty"
    end
    local slots = button == KeyRingButton and 1 or ContainerFrame_GetContainerNumSlots(button:GetBagID())
    for i, region in ipairs(shapes) do
        region:ClearAllPoints()
        region:SetPoint("CENTER")
        region:SetSize(size, size)
        region:SetAtlas(i > 2 and glow or (slots and slots > 0) and ring or empty)
    end

    -- Retail's round icon mask sits 2px inside a 30px slot or the 48px backpack, 4px on the shadowed side.
    local mask, inset = masks[button], size * 2 / (backpack and 48 or 30)
    if not mask then
        mask = button:CreateMaskTexture()
        mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", CLAMP, CLAMP)
        masks[button] = mask
    end
    mask:ClearAllPoints()
    mask:SetPoint("TOPLEFT", normal, "TOPLEFT", inset, -inset)
    mask:SetPoint("BOTTOMRIGHT", normal, "BOTTOMRIGHT", -2 * inset, 2 * inset)
    if not styled[button] then
        styled[button] = true
        for _, region in ipairs(maskable(button)) do region:AddMaskTexture(mask) end
    end
    -- The backpack atlas already holds the bag; Forever's own bag icon would cover it.
    button.icon:SetAlpha(backpack and 0 or 1)
    button:SetScale(backpack and 1 or 30 / size)
end

local function fadeDividers()
    local alpha = addon.db.retailBars and 0 or 1
    for _, pool in ipairs({BagsBar.HorizontalDividersPool or {}, BagsBar.VerticalDividersPool or {}}) do
        if pool.EnumerateActive then
            for divider in pool:EnumerateActive() do divider:SetAlpha(alpha) end
        end
    end
end

-- Retail's collapse arrow ships in Forever, hidden by BagsBar.hideExpandToggle. Showing Blizzard's own button keeps
-- its click in Blizzard's code: it flips the expandBagBar CVar, and the bag manager reports the state. Folded slots
-- are faded and tucked behind the backpack rather than hidden, so none of Blizzard's show/hide scripts run from here.
local FOLDING = {CharacterBag0Slot = true, CharacterBag1Slot = true, CharacterBag2Slot = true, CharacterBag3Slot = true}
-- ItemButtonMixin replaces SetAlpha with a Lua method that fades only the icon and count; this is the frame's own.
local frameAlpha = getmetatable(UIParent).__index.SetAlpha
local foldPending = false

local function layoutBags()
    local toggle, backpack = BagBarExpandToggle, MainMenuBarBackpackButton
    if not (toggle and backpack and BagsBar.GetBagButtonAnchorPoints) then return end
    local on = addon.db.retailBars
    if not on and not toggle:IsShown() then return end
    if InCombatLockdown() and BagsBar:IsProtected() then foldPending = true; return end
    foldPending = false
    local open = not on or MainMenuBarBagManager:ShouldBarExpand()
    local point, relativePoint, x, y = BagsBar:GetBagButtonAnchorPoints()
    local anchor = backpack
    toggle:SetShown(on)
    if on then
        local wide = BagsBar:IsHorizontal()
        toggle:SetSize(wide and 10 or 16, wide and 16 or 10)
        toggle:ClearAllPoints()
        toggle:SetPoint(point, backpack, relativePoint)
        toggle:UpdateOrientation()
        anchor = toggle
    end
    -- The same chain Blizzard's layout builds, with the arrow first and folded slots left out.
    for _, button in MainMenuBarBagManager:EnumerateBagButtons() do
        if button ~= backpack and button:IsShown() then
            local foldable = FOLDING[button:GetName()]
            local fold = foldable and not open
            if foldable then
                frameAlpha(button, fold and 0 or 1)
                button:EnableMouse(not fold)
            end
            button:ClearAllPoints()
            if fold then
                button:SetPoint("CENTER", backpack)
            else
                button:SetPoint(point, anchor, relativePoint, x, y)
                anchor = button
            end
        end
    end
end

local bagEvents = CreateFrame("Frame")
bagEvents:SetScript("OnEvent", function(_, event)
    -- Blizzard lays the bar out on VARIABLES_LOADED through a function reference no hook can reach.
    if event == "VARIABLES_LOADED" then return C_Timer.After(0, layoutBags) end
    if foldPending then layoutBags() end
end)

function addon.UpdateBarStyle()
    local on = addon.db.retailBars
    for _, art in ipairs({MicroMenu.BorderArt or false, MicroMenu.BackgroundArt or false, BagsBar.BorderArt or false}) do
        if art then art:SetAlpha(on and 0 or 1) end
    end
    fadeDividers()
    for _, name in ipairs(MICRO) do
        if _G[name] then styleMicro(_G[name], on) end
    end
    for _, name in ipairs(BAGS) do
        if _G[name] then styleBag(_G[name]) end
    end
    layoutBags()
    styleCaps()
    addon.UpdateStatusBars()
    addon.LiftBottomFrames()
end

function addon.InitializeBarStyle()
    for _, name in ipairs(MICRO) do
        local button = _G[name]
        for setter, getter in pairs(button and STATES or {}) do
            hooksecurefunc(button, setter, function(self, atlas)
                if addon.db.retailBars then paint(self[getter](self), atlas) end
            end)
        end
    end
    for _, name in ipairs(BAGS) do
        if _G[name] and _G[name].UpdateTextures then hooksecurefunc(_G[name], "UpdateTextures", styleBag) end
    end
    hooksecurefunc(MainActionBar, "UpdateEndCaps", styleCaps)
    hooksecurefunc(BagsBar, "UpdateDividers", fadeDividers)
    -- Blizzard re-lays the bar on expand changes through a stored reference to Layout, so hook the manager too.
    hooksecurefunc(BagsBar, "Layout", layoutBags)
    hooksecurefunc(MainMenuBarBagManager, "OnExpandBarChanged", layoutBags)
    bagEvents:RegisterEvent("VARIABLES_LOADED")
    bagEvents:RegisterEvent("PLAYER_REGEN_ENABLED")
    addon.UpdateBarStyle()
end
