local _, addon = ...
local secret = issecretvalue or function() return false end

-- Row kinds sort money first, then currency, then items.
local ITEM, CURRENCY, MONEY = 1, 2, 3
local QUEST_ONGOING, QUEST_NEW = 1, 2
local PAD, TOP_PAD, BOTTOM_PAD = 12, 8, 10 -- space around the rows
local FADE, BOTTOM_FADE = 48, 16 -- soft edges of the backdrop beyond the window
local COIN_ICON = "Interface\\Icons\\INV_Misc_Coin_01"
local TAKE_ALL = "Take All"
local CLASS_RANK = {[2] = 90, [4] = 80, [12] = 99}
local TERTIARY = {"ITEM_MOD_CR_LIFESTEAL_SHORT", "ITEM_MOD_CR_AVOIDANCE_SHORT", "ITEM_MOD_CR_SPEED_SHORT", "ITEM_MOD_CR_STURDINESS_SHORT"}
local TERTIARY_BUILT_IN = {[251783] = "ITEM_MOD_CR_SPEED_SHORT", [262754] = "ITEM_MOD_CR_SPEED_SHORT"}
local HIDDEN_CURRENCIES = {[3437] = true, [3438] = true, [3439] = true, [3440] = true, [3441] = true, [3513] = true}
local NO_CAP_WARNING = {[3068] = true, [3143] = true}
local NPC_INTERACTIONS = {3, 4, 5, 8, 10, 12, 17} -- gossip, quest giver, merchant, banker, guild bank, vendor, mail
local BRIGHT = {[1] = CreateColor(0.92, 0.92, 0.92), [3] = CreateColor(105/255, 158/255, 1), [4] = CreateColor(185/255, 83/255, 1)}
local MODIFIERS = {LSHIFT = SHIFT_KEY_TEXT or "Shift", RSHIFT = SHIFT_KEY_TEXT or "Shift", LCTRL = CTRL_KEY_TEXT or "Ctrl",
    RCTRL = CTRL_KEY_TEXT or "Ctrl", LALT = ALT_KEY_TEXT or "Alt", RALT = ALT_KEY_TEXT or "Alt"}
local SAMPLES = {
    {quality = 4, name = "Awesome Epic Item", icon = 4622270, quantity = 1},
    {quality = 3, name = "Awesome Rare Item", icon = 463446, quantity = 20},
    {quality = 2, name = "Awesome Uncommon Item", icon = 4549280, quantity = 100},
    {quality = 1, name = "Common Item", icon = 2967113, quantity = 50},
}
addon.modifierNames = MODIFIERS

local db
local size = {}
local font = CreateFont("Redux_LootFont")
font:SetFont(STANDARD_TEXT_FONT, 12, "OUTLINE")
local win = CreateFrame("Frame", nil, UIParent)
local events, money, fast = CreateFrame("Frame"), CreateFrame("Frame"), CreateFrame("Frame")
local active, pool, queue = {}, {}, {}
local current, inSlot, dirty = {}, {}, {}
local mode, windowEnabled, errorMode, lootCount, lootOpen, lootReady, lootTime, fishingSound
local playerMoney, playerGUID, listening, unlistenTimer, queueTimer, watcher, processed
local currencyCache, deferCurrency, masterAvailable, muted, warned, resolving
local questTypes = {}

local function QualityColor(quality)
    quality = quality or 1
    if db.LootUI_UseCustomColor and ColorManager and ColorManager.GetColorDataForItemQuality then
        local data = ColorManager.GetColorDataForItemQuality(quality)
        if data then return data.color end
    end
    return BRIGHT[quality] or (ITEM_QUALITY_COLORS[quality] or ITEM_QUALITY_COLORS[1]).color
end

function addon.TransmogEnabled()
    local rule = Enum.GameRule and Enum.GameRule.TransmogEnabled
    if rule and C_GameRules and C_GameRules.IsGameRuleActive then return C_GameRules.IsGameRuleActive(rule) end
    return C_TransmogCollection ~= nil
end

local function UpdateSizes()
    local fontSize = db.LootUI_FontSize
    font:SetFont((_G.ObjectiveTrackerFont14 or GameFontNormal):GetFont(), fontSize, "OUTLINE")
    local scaled = GetLocale():find("^zh") and Round(0.8 * fontSize) or fontSize
    size.icon = Round(32 / 12 * scaled)
    size.border = math.max(1, Round(size.icon / 16))
    size.gap = Round(size.icon / 4)
    size.countGap = Round(0.5 * scaled)
    size.name = Round(16 * fontSize)
    size.row = size.icon + size.gap + Round(3 * scaled) + size.name
end

-- Loot data ------------------------------------------------------------------------------------------

local function StripMarkup(text)
    return text and (text:gsub("|A.-|a", ""):gsub("|T.-|t", ""))
end

local function ItemData(link, slot, icon, name, quantity, quality, locked, questType)
    local id, _, _, _, texture, classID, subclassID = C_Item.GetItemInfoInstant(link)
    if not id then return end
    if questType then questTypes[id] = questType else questType = questTypes[id] end
    if not (name and quality) then
        -- Quest items announced in chat outside a loot window come from elsewhere.
        if classID == 12 and not (lootTime and time() - lootTime <= 2) then return end
        local itemName, _, itemQuality = C_Item.GetItemInfo(link)
        name, quality = name or itemName, quality or itemQuality
    end
    return {slotType = ITEM, slotIndex = slot, id = id, link = link, icon = icon or texture, name = StripMarkup(name),
        quantity = quantity or 1, quality = quality or 1, locked = locked, questType = questType or 0,
        classID = classID or -1, subclassID = subclassID or -1, hideCount = classID == 2 or classID == 4}
end

local function CurrencyData(id, slot, icon, name, quantity, quality, locked, link)
    return {slotType = CURRENCY, slotIndex = slot, id = id, icon = icon, name = name, quantity = quantity or 1,
        quality = quality or 1, locked = locked, questType = 0, classID = -1, subclassID = -1,
        link = link or (C_CurrencyInfo.GetCurrencyLink and C_CurrencyInfo.GetCurrencyLink(id, quantity or 1))}
end

local function MoneyData(amount, slot, icon, name)
    return {slotType = MONEY, slotIndex = slot or 0, icon = icon or COIN_ICON, name = name, quantity = amount or 0,
        quality = 1, questType = 0, classID = -1, subclassID = -1}
end

local function SlotData(slot)
    local icon, name, quantity, currencyID, quality, locked, isQuestItem, questID, isActive, isCoin = GetLootSlotInfo(slot)
    local slotType = GetLootSlotType(slot)
    if isCoin or slotType == 2 then
        return MoneyData(quantity, slot, icon, name and name:gsub("%c+", ", "))
    elseif slotType == 1 then
        local link, questType = GetLootSlotLink(slot)
        if questID and not isActive then
            questType = QUEST_NEW
        elseif questID or isQuestItem then
            questType = QUEST_ONGOING
        end
        return link and ItemData(link, slot, icon, name, quantity, quality, locked, questType)
    elseif currencyID then
        return CurrencyData(currencyID, slot, icon, name, quantity, quality, locked, GetLootSlotLink(slot))
    end
end

local function SlotChanged(slot, data)
    local icon, _, quantity, _, quality, _, _, _, _, isCoin = GetLootSlotInfo(slot)
    local slotType = (isCoin or GetLootSlotType(slot) == 2) and MONEY or data.slotType
    return slotType ~= data.slotType or icon ~= data.icon or quantity ~= data.quantity or quality ~= data.quality
end

local function BuildLoot()
    local count = GetNumLootItems()
    if count <= 0 then return end
    if count ~= lootCount then current, inSlot, lootCount = {}, {}, count end
    for slot = 1, count do
        inSlot[slot] = LootSlotHasItem(slot)
        if inSlot[slot] and (not current[slot] or SlotChanged(slot, current[slot])) then current[slot] = SlotData(slot) end
    end
end

local function Sort(a, b)
    local la, lb = a.looted and 1 or 0, b.looted and 1 or 0
    if la ~= lb then return la < lb end
    if a.slotType ~= b.slotType then return a.slotType > b.slotType end
    if a.questType ~= b.questType then return a.questType > b.questType end
    if a.quality ~= b.quality then return a.quality > b.quality end
    local ca, cb = CLASS_RANK[a.classID] or a.classID, CLASS_RANK[b.classID] or b.classID
    if ca ~= cb then return ca > cb end
    if (a.name or "") ~= (b.name or "") then return (a.name or "") < (b.name or "") end
    return a.slotIndex < b.slotIndex
end

local function SortedLoot(remainingOnly)
    local list = {}
    for slot, data in pairs(current) do
        data.looted = not LootSlotHasItem(slot)
        if not (remainingOnly and data.looted) then list[#list + 1] = data end
    end
    table.sort(list, Sort)
    return #list > 0 and list or nil
end

-- Grey items share one row while Combine is on.
local function MergeJunk(into, data)
    if not (db.LootUI_CombineItem and into.slotType == ITEM and data.slotType == ITEM and into.quality == 0 and data.quality == 0) then return end
    local list = into.merged or {{id = into.id, link = into.link, icon = into.icon, quantity = into.quantity}}
    for _, entry in ipairs(data.merged or {data}) do
        local found
        for _, existing in ipairs(list) do
            if existing.id == entry.id then existing.quantity, found = existing.quantity + entry.quantity, true; break end
        end
        if not found then list[#list + 1] = {id = entry.id, link = entry.link, icon = entry.icon, quantity = entry.quantity} end
    end
    into.merged = list
    return true
end

local function Merge(into, data)
    if into.slotType ~= data.slotType then return end
    if into.id == data.id and not into.merged and not data.merged then
        into.quantity = into.quantity + data.quantity
        return true
    end
    return MergeJunk(into, data)
end

local function RareInfo(data)
    if data.slotType ~= ITEM or data.merged or not data.id then return end
    local class, subclass = data.classID, data.subclassID
    if data.id == 224025 or class == 17 or (class == 15 and (subclass == 2 or subclass == 5)) then return true end
    if (class == 2 or class == 4) and data.link and C_Item.GetItemStats then
        local stats = C_Item.GetItemStats(data.link)
        for _, key in ipairs(stats and TERTIARY or {}) do
            if stats[key] and TERTIARY_BUILT_IN[data.id] ~= key then return true, _G[key] end
        end
    end
end

local function NewAppearance(link)
    if not (db.LootUI_NewTransmogIcon and link and addon.TransmogEnabled() and C_TransmogCollection) then return end
    local _, source = C_TransmogCollection.GetItemInfo(link)
    return source and source ~= 0 and not C_TransmogCollection.PlayerHasTransmogItemModifiedAppearance(source)
end

local function CurrencyCap(id, pending)
    if NO_CAP_WARNING[id] then return end
    local info = C_CurrencyInfo.GetCurrencyInfo(id)
    local max = info and info.maxQuantity
    if not (max and max > 0) then return end
    local owned = info.useTotalEarnedForMaxQty and info.totalEarned or info.quantity
    if owned >= max or owned + pending > max then return owned .. "/" .. max end
end

local function CraftQuality(link)
    local trade = C_TradeSkillUI
    if not trade then return end
    return (trade.GetItemReagentQualityInfo and trade.GetItemReagentQualityInfo(link))
        or (trade.GetItemCraftedQualityInfo and trade.GetItemCraftedQualityInfo(link))
end

local function HasUnopenedContainer(itemID)
    for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4 do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.itemID == itemID and info.hasLoot then return true end
        end
    end
end

-- Rows -----------------------------------------------------------------------------------------------

local function SetGlow(row, quality)
    if not quality then row.pulse:Stop(); row.glow:Hide(); return end
    row.glow:SetAtlas(NEW_ITEM_ATLAS_BY_QUALITY and NEW_ITEM_ATLAS_BY_QUALITY[quality] or "bags-glow-white")
    row.glow:Show()
    if not row.pulse:IsPlaying() then row.pulse:Play() end
end

local function UpdateOwned(row)
    local data, text = row.data, ""
    if db.LootUI_ShowItemCount and data and not data.merged then
        if data.owned then
            text = data.owned
        elseif data.slotType == ITEM and data.id then
            local owned = C_Item.GetItemCount(data.id)
            text = owned > 0 and owned or ""
        elseif data.slotType == CURRENCY and data.id then
            local info = C_CurrencyInfo.GetCurrencyInfo(data.id)
            text = info and info.quantity > 9999 and AbbreviateNumbers(info.quantity) or ""
        end
    end
    row.owned:SetText(text)
end

local function StackIcons(row, merged)
    local shown = merged and #merged > 1 and math.min(#merged, 4) or 0
    row.stack = row.stack or {}
    local side = size.icon / (1 + (shown - 1) * 0.15)
    local step = side * 0.15
    for i = 1, 4 do
        local icon = row.stack[i]
        if not icon and i <= shown then
            icon = row:CreateTexture(nil, "ARTWORK", nil, 7 - 2 * i)
            icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            icon.border = row:CreateTexture(nil, "ARTWORK", nil, 6 - 2 * i)
            icon.border:SetColorTexture(1, 1, 1)
            icon.border:SetPoint("CENTER", icon)
            row.stack[i] = icon
        end
        if icon then
            icon:SetShown(i <= shown)
            icon.border:SetShown(i <= shown)
            if i <= shown then
                local shade = 1 - (i - 1) * 0.2
                icon:SetSize(side, side)
                icon.border:SetSize(side + 2 * size.border, side + 2 * size.border)
                icon:SetPoint("TOPLEFT", row.ref, "LEFT", (i - 1) * step, size.icon / 2 - (i - 1) * step)
                icon:SetTexture(merged[i].icon)
                icon:SetVertexColor(shade, shade, shade)
                icon.border:SetVertexColor(0.62 * shade, 0.62 * shade, 0.62 * shade)
            end
        end
    end
    return shown > 0
end

local function Render(row, grew)
    local data = row.data
    local color, name, quantity = QualityColor(data.quality), data.name or "", data.quantity
    local rare, subtitle = RareInfo(data)
    local r, g, b = color:GetRGB()
    row.overlay:Hide()
    row.mark:Hide()
    row.craft:Hide()
    row.icon:SetSize(size.icon, size.icon)
    row.border:SetSize(size.icon + 2 * size.border, size.icon + 2 * size.border)
    row.icon:SetTexture(data.icon)
    if data.locked then row.icon:SetVertexColor(0.9, 0, 0) else row.icon:SetVertexColor(1, 1, 1) end
    row.mark:SetSize(Round(size.icon * 0.6), Round(size.icon * 0.6))

    if data.slotType == MONEY then
        name = data.name or GetMoneyString(data.quantity, true)
    elseif data.merged then
        name, quantity = "Junk Items", 0
        for _, entry in ipairs(data.merged) do quantity = quantity + entry.quantity end
    elseif data.slotType == ITEM and data.link then
        if data.questType ~= 0 then
            row.overlay:SetTexture(data.questType == QUEST_NEW and TEXTURE_ITEM_QUEST_BANG or TEXTURE_ITEM_QUEST_BORDER)
            row.overlay:SetTexCoord(0, 1, 0, 1)
            row.overlay:Show()
            r, g, b = 1, 195/255, 41/255
        else
            local quality = CraftQuality(data.link)
            if quality and quality.iconInventory then
                row.craft:SetAtlas(quality.iconInventory, true)
                row.craft:Show()
            elseif C_Item.IsCosmeticItem and C_Item.IsCosmeticItem(data.link) then
                row.overlay:SetAtlas("CosmeticIconFrame")
                row.overlay:Show()
                r, g, b = 1, 0, 1
            elseif (data.classID == 2 or data.classID == 4) and NewAppearance(data.link) then
                row.mark:Show()
            end
        end
    elseif data.slotType == CURRENCY and data.id then
        local cap = CurrencyCap(data.id, data.slotIndex > 0 and data.quantity or 0)
        if cap then
            name = name .. "\n|cffff4800" .. cap .. "|r"
            r, g, b = 1, 0, 0
        end
    end
    if subtitle then name = name .. "\n|cff19ff19" .. subtitle .. "|r" end

    local stacked = StackIcons(row, data.merged)
    row.icon:SetShown(not stacked)
    row.border:SetShown(not stacked)
    row.border:SetVertexColor(r, g, b)
    SetGlow(row, rare and data.quality)
    if data.classID == 15 and data.subclassID == 4 then
        C_Timer.After(0.5, function()
            if row.data == data and HasUnopenedContainer(data.id) then SetGlow(row, data.quality) end
        end)
    end
    UpdateOwned(row)

    local showCount = data.slotType ~= MONEY and quantity > 0 and not (data.hideCount and quantity < 2)
    local x = size.icon + size.gap
    row.count:SetShown(showCount)
    row.count:SetPoint("LEFT", row.ref, "LEFT", x, 0)
    if showCount then
        row.count:SetText("+" .. quantity)
        if grew then row.countPulse:Restart() end
        x = x + row.count:GetStringWidth() + size.countGap
    end
    row.text:SetPoint("LEFT", row.ref, "LEFT", x, 0)
    row.text:SetWidth(size.name)
    row.text:SetText(name)
    row.text:SetTextColor(QualityColor(data.slotType == MONEY and 1 or data.quality):GetRGB())
    row.textX = x
    row.needWidth = x + row.text:GetWrappedWidth()
    row:SetHeight(math.max(size.icon, row.text:GetStringHeight()))
end

local function ShowTooltip(row)
    local data = row.data
    if not data then return end
    if mode == "manual" then
        if not (row.hasItem and LootSlotHasItem(data.slotIndex)) or data.slotType == MONEY then
            if GameTooltip:IsOwned(row) then GameTooltip:Hide() end
            return
        end
        GameTooltip:SetOwner(row, "ANCHOR_RIGHT", -PAD, 0)
        if data.slotType == ITEM then GameTooltip:SetLootItem(data.slotIndex) else GameTooltip:SetLootCurrency(data.slotIndex) end
        local compare = ShoppingTooltip1
        if compare and compare:IsShown() then
            local left, compareLeft = GameTooltip:GetLeft(), compare:GetLeft()
            if left and compareLeft and not secret(left) and not secret(compareLeft) and compareLeft < left then
                GameTooltip:ClearAllPoints()
                GameTooltip:SetPoint("BOTTOMRIGHT", row, "TOPLEFT")
            end
        end
    elseif mode == "notify" then
        local link = data.merged and data.merged[1].link or data.link
        if not link then return end
        GameTooltip:SetOwner(row, "ANCHOR_RIGHT", -(row:GetWidth() - row.textX - row.text:GetWrappedWidth()), 0)
        if data.slotType == CURRENCY then GameTooltip:SetCurrencyByID(data.id) else GameTooltip:SetHyperlink(link) end
    end
end

local function Shift(row, elapsed)
    row.shift = row.shift + (row.shiftTo - row.shift) * math.min(1, 12 * elapsed)
    if math.abs(row.shiftTo - row.shift) < 0.2 then
        row.shift = row.shiftTo
        row:SetScript("OnUpdate", nil)
    end
    row.ref:SetPoint("LEFT", row.shift, 0)
end

local function RowEnter(row)
    if mode == "manual" and row.hasItem then
        row.highlight:SetVertexColor(QualityColor(row.data.quality):GetRGB())
        row.highlight:Show()
        row.shiftTo = 8
        row:SetScript("OnUpdate", Shift)
    end
    ShowTooltip(row)
end

local function RowLeave(row)
    if GameTooltip:IsOwned(row) then GameTooltip:Hide() end
    row.highlight:Hide()
    row.shiftTo = 0
    row:SetScript("OnUpdate", Shift)
end

-- Returns true when a modifier click was meant for the link (chat link, dressing room) rather than looting.
local function ModifiedClick(link)
    if not (link and IsModifiedClick()) then return end
    if InCombatLockdown() and IsModifiedClick("DRESSUP") then return true end
    return HandleModifiedItemClick(link)
end

local function RowClick(row)
    local data = row.data
    if mode ~= "manual" or not data or ModifiedClick(data.link) then return end
    LootSlot(data.slotIndex)
end

local function CreateRow()
    local row = CreateFrame("Button", nil, win)
    row:RegisterForClicks("LeftButtonUp")
    row.ref = row:CreateTexture()
    row.ref:SetSize(1, 1)
    row.ref:SetPoint("LEFT")
    row.highlight = row:CreateTexture(nil, "BACKGROUND")
    row.highlight:SetTexture("Interface\\QuestFrame\\UI-QuestLogTitleHighlight")
    row.highlight:SetBlendMode("ADD")
    row.highlight:SetPoint("TOPLEFT", -PAD, 4)
    row.highlight:SetPoint("BOTTOMRIGHT", 0, -4)
    row.highlight:Hide()
    row.icon = row:CreateTexture(nil, "ARTWORK", nil, 1)
    row.icon:SetPoint("LEFT", row.ref, "LEFT")
    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    row.border = row:CreateTexture(nil, "ARTWORK", nil, 0) -- quality-colored frame behind the cropped icon
    row.border:SetColorTexture(1, 1, 1)
    row.border:SetPoint("CENTER", row.icon)
    row.overlay = row:CreateTexture(nil, "OVERLAY", nil, 1)
    row.overlay:SetAllPoints(row.icon)
    row.mark = row:CreateTexture(nil, "OVERLAY", nil, 2)
    row.mark:SetAtlas("Crosshair_Transmogrify_32")
    row.mark:SetPoint("CENTER", row.icon, "TOPRIGHT", -4, -4)
    row.mark:SetSize(18, 18)
    row.craft = row:CreateTexture(nil, "OVERLAY", nil, 3)
    row.craft:SetPoint("TOPLEFT", row.icon, -3, 2)
    row.glow = row:CreateTexture(nil, "OVERLAY", nil, 4)
    row.glow:SetAllPoints(row.icon)
    row.glow:SetBlendMode("ADD")
    row.pulse = row.glow:CreateAnimationGroup()
    row.pulse:SetLooping("BOUNCE")
    local glowFade = row.pulse:CreateAnimation("Alpha")
    glowFade:SetFromAlpha(1)
    glowFade:SetToAlpha(0.3)
    glowFade:SetDuration(0.8)
    row.owned = row:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    row.owned:SetPoint("BOTTOMRIGHT", row.icon, -1, 1)
    row.count = row:CreateFontString(nil, "ARTWORK", "Redux_LootFont")
    row.countPulse = row.count:CreateAnimationGroup()
    local countFade = row.countPulse:CreateAnimation("Alpha")
    countFade:SetFromAlpha(0.2)
    countFade:SetToAlpha(1)
    countFade:SetDuration(0.3)
    row.text = row:CreateFontString(nil, "ARTWORK", "Redux_LootFont")
    row.text:SetJustifyH("LEFT")
    row.slide = row:CreateAnimationGroup()
    row.slide:SetToFinalAlpha(true)
    row.slideMove = row.slide:CreateAnimation("Translation")
    row.slideMove:SetOffset(-16, 0)
    row.slideMove:SetDuration(0.25)
    row.slideFade = row.slide:CreateAnimation("Alpha")
    row.slideFade:SetFromAlpha(1)
    row.slideFade:SetToAlpha(0)
    row.slideFade:SetDuration(0.25)
    row:SetScript("OnEnter", RowEnter)
    row:SetScript("OnLeave", RowLeave)
    row:SetScript("OnClick", RowClick)
    row.UpdateTooltip = ShowTooltip
    return row
end

local function SetRowMouse(row)
    if mode == "manual" and row.hasItem then
        row:EnableMouse(true)
    else
        row:EnableMouse(false)
        row:EnableMouseMotion(mode == "notify")
    end
end

local function AddRow(data, hasItem)
    local row = table.remove(pool) or CreateRow()
    row.data, row.hasItem, row.fading = data, hasItem, nil
    row.shift, row.shiftTo = 0, 0
    row.ref:SetPoint("LEFT", 0, 0)
    row:SetAlpha(1)
    Render(row)
    SetRowMouse(row)
    row:Show()
    active[#active + 1] = row
    return row
end

local function Release()
    for i = #active, 1, -1 do
        local row = active[i]
        row:Hide()
        row:SetScript("OnUpdate", nil)
        row.slide:Stop()
        row.pulse:Stop()
        row.highlight:Hide()
        row.data = nil
        pool[#pool + 1] = row
        active[i] = nil
    end
end

local function Slide(row, delay)
    row.hasItem = false
    SetRowMouse(row)
    row.slideMove:SetStartDelay(delay)
    row.slideFade:SetStartDelay(delay)
    row.slide:Play()
end

-- Window ---------------------------------------------------------------------------------------------

-- The backdrop is plain color textures: a dark body that fades out past the right and bottom edges,
-- with faint lines along the top and left. Every piece is a gradient whose colors carry the final
-- alpha, because a texture's SetAlpha doesn't dim its gradient (the fades drew darker than the body).
local backdrop = {}
-- from/to: strength at the left and right (HORIZONTAL) or bottom and top (VERTICAL) ends.
local function BackdropTexture(orientation, from, to, white, layer)
    local texture = win:CreateTexture(nil, layer or "BACKGROUND")
    texture:SetColorTexture(1, 1, 1)
    backdrop[#backdrop + 1] = {texture = texture, orientation = orientation, from = from, to = to, white = white and 1 or 0}
    return texture
end
local function ShadeBackdrop(alpha)
    for _, piece in ipairs(backdrop) do
        local v = piece.white
        piece.texture:SetGradient(piece.orientation, CreateColor(v, v, v, piece.from * alpha), CreateColor(v, v, v, piece.to * alpha))
    end
end

local body = BackdropTexture("HORIZONTAL", 1, 1)
body:SetPoint("BOTTOMRIGHT")
local bodyFade = BackdropTexture("HORIZONTAL", 1, 0)
bodyFade:SetPoint("TOPLEFT", body, "TOPRIGHT")
bodyFade:SetPoint("BOTTOMLEFT", body, "BOTTOMRIGHT")
bodyFade:SetWidth(FADE)
-- The bottom edge fades in 1-unit slices, so the corner fades both down and to the right.
local above = body
for i = 1, BOTTOM_FADE do
    local strength = 1 - (i - 0.5) / BOTTOM_FADE
    local slice = BackdropTexture("HORIZONTAL", strength, strength)
    slice:SetPoint("TOPLEFT", above, "BOTTOMLEFT")
    slice:SetPoint("TOPRIGHT", above, "BOTTOMRIGHT")
    slice:SetHeight(1)
    local corner = BackdropTexture("HORIZONTAL", strength, 0)
    corner:SetPoint("TOPLEFT", slice, "TOPRIGHT")
    corner:SetPoint("BOTTOMLEFT", slice, "BOTTOMRIGHT")
    corner:SetWidth(FADE)
    above = slice
end
local topLine = BackdropTexture("HORIZONTAL", 0.8, 0, true, "BORDER")
topLine:SetPoint("BOTTOMLEFT", body, "TOPLEFT")
topLine:SetPoint("BOTTOMRIGHT", bodyFade, "TOPRIGHT")
PixelUtil.SetHeight(topLine, 1)
local leftLine = BackdropTexture("VERTICAL", 0, 0.8, true, "BORDER")
leftLine:SetPoint("TOPRIGHT", body, "TOPLEFT")
leftLine:SetPoint("BOTTOMRIGHT", above, "BOTTOMLEFT")
PixelUtil.SetWidth(leftLine, 1)

local title = win:CreateFontString(nil, "ARTWORK", "Redux_LootFont")
title:SetPoint("BOTTOMLEFT", win, "TOPLEFT", PAD, 5)
title:SetTextColor(NORMAL_FONT_COLOR:GetRGB())
title:SetText(YOU_RECEIVED_LABEL or "You received")

-- Take All: a flat button with the hotkey drawn as a small keycap.
local takeAll = CreateFrame("Button", nil, win)
takeAll:SetHeight(20)
takeAll:SetPoint("BOTTOMLEFT", win, "TOPLEFT", PAD - 4, 2)
local takeAllBg = takeAll:CreateTexture(nil, "BACKGROUND")
takeAllBg:SetAllPoints()
takeAllBg:SetColorTexture(1, 1, 1, 0.08)
local takeAllText = takeAll:CreateFontString(nil, "ARTWORK", "GameFontNormal")
takeAllText:SetText(TAKE_ALL)
local keycap = CreateFrame("Frame", nil, takeAll)
keycap:SetHeight(15)
keycap:SetPoint("LEFT", 4, 0)
local keyEdge = keycap:CreateTexture(nil, "BACKGROUND")
keyEdge:SetAllPoints()
keyEdge:SetColorTexture(0.55, 0.55, 0.55)
local keyFace = keycap:CreateTexture(nil, "BORDER")
keyFace:SetPoint("TOPLEFT", 1, -1)
keyFace:SetPoint("BOTTOMRIGHT", -1, 2)
keyFace:SetColorTexture(0.12, 0.12, 0.12)
local keyText = keycap:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
keyText:SetPoint("CENTER", 0, 1)
takeAll:SetScript("OnEnter", function()
    takeAllBg:SetColorTexture(1, 1, 1, 0.16)
    takeAllText:SetTextColor(HIGHLIGHT_FONT_COLOR:GetRGB())
end)
takeAll:SetScript("OnLeave", function()
    takeAllBg:SetColorTexture(1, 1, 1, 0.08)
    takeAllText:SetTextColor(NORMAL_FONT_COLOR:GetRGB())
end)

-- Close: a small grey X drawn with two lines.
local close = CreateFrame("Button", nil, win)
close:SetSize(16, 16)
close:SetPoint("BOTTOMRIGHT", win, "TOPRIGHT", -4, 4)
local cross = {close:CreateLine(nil, "ARTWORK"), close:CreateLine(nil, "ARTWORK")}
cross[1]:SetStartPoint("TOPLEFT", 4, -4)
cross[1]:SetEndPoint("BOTTOMRIGHT", -4, 4)
cross[2]:SetStartPoint("TOPRIGHT", -4, -4)
cross[2]:SetEndPoint("BOTTOMLEFT", 4, 4)
for _, line in ipairs(cross) do
    line:SetColorTexture(1, 1, 1)
    line:SetThickness(1.5)
    line:SetAlpha(0.55)
end
close:SetScript("OnEnter", function() for _, line in ipairs(cross) do line:SetAlpha(1) end end)
close:SetScript("OnLeave", function() for _, line in ipairs(cross) do line:SetAlpha(0.55) end end)
local pageDots = {}

local function IsFocused()
    return win:IsShown() and win:IsMouseOver(win.header or 0, -BOTTOM_FADE, 0, FADE)
end

local function SetPages(pages)
    for i = 1, math.max(pages - 1, #pageDots) do
        local dot = pageDots[i]
        if not dot then
            dot = win:CreateTexture(nil, "ARTWORK")
            dot:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
            dot:SetVertexColor(1, 1, 1, 0.7)
            dot:SetSize(5, 5)
            pageDots[i] = dot
        end
        dot:SetPoint("CENTER", win, "LEFT", PAD / 2, (pages - 2) * 5 - (i - 1) * 10)
        dot:SetShown(i < pages)
    end
end

local function Layout()
    local y, width = TOP_PAD, 0
    for _, row in ipairs(active) do
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", PAD, -y)
        y = y + row:GetHeight()
        row.bottom = y
        y = y + size.gap
        width = math.max(width, row.needWidth)
    end
    width = math.min(width, size.row)
    if mode == "manual" then width = width + 8 end -- room for the hover nudge
    for _, row in ipairs(active) do row:SetWidth(width) end
    -- Width from the left padding to the right edge that the header controls need.
    local header = (takeAll:IsShown() and takeAll:GetWidth() + 4) or (title:IsShown() and title:GetStringWidth() + 8) or 0
    if close:IsShown() then header = header + 20 end
    win:SetSize(math.max(width + PAD, header) + PAD, y - size.gap + BOTTOM_PAD)
end

-- After a manual pickup the window ends below the lowest item that is left (unless it grows upwards).
local function ShrinkToRemaining()
    if win:GetPoint(1) == "BOTTOMLEFT" then return end
    for i = #active, 1, -1 do
        if active[i].hasItem then return win:SetHeight(active[i].bottom + BOTTOM_PAD) end
    end
end

local function LoadPosition()
    win:ClearAllPoints()
    local point = db.LootUI_GrowUpwards and "BOTTOMLEFT" or "TOPLEFT"
    if db.LootUI_PositionX and db.LootUI_PositionY then
        win:SetPoint(point, UIParent, "BOTTOMLEFT", db.LootUI_PositionX, db.LootUI_PositionY)
    else
        local width, height = WorldFrame:GetSize()
        width = math.min(width, height * 16 / 9)
        win:SetPoint(point, UIParent, "CENTER", math.floor((0.5 - 1 / 3) * width / UIParent:GetEffectiveScale()), 0)
    end
end

local function PositionUnderMouse()
    local x, y = GetCursorPosition()
    local scale = win:GetEffectiveScale()
    win:ClearAllPoints()
    win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale - size.icon - PAD, math.max(y / scale + 24, 350))
    win:Raise()
end

local function UpdateStrata()
    if C_PlayerInteractionManager.IsInteractingWithNpcOfType(40) then -- scrapping machine
        win:SetFrameStrata("LOW")
    elseif mode == "preview" then
        win:SetFrameStrata("HIGH")
    elseif db.LootUI_LowFrameStrata and mode ~= "manual" then
        win:SetFrameStrata("MEDIUM")
        win:Lower()
    else
        win:SetFrameStrata("DIALOG")
    end
end

local function UpdateTakeAll(inCombat)
    local key = db.LootUI_UseHotkey and db.LootUI_HotkeyName
    local name = key and (MODIFIERS[key] or (not (inCombat or InCombatLockdown()) and GetBindingText(key)))
    takeAllText:ClearAllPoints()
    if name then
        keyText:SetText(name)
        keycap:SetWidth(math.max(15, Round(keyText:GetStringWidth()) + 8))
        keycap:Show()
        takeAllText:SetPoint("LEFT", keycap, "RIGHT", 5, 0)
    else
        keycap:Hide()
        takeAllText:SetPoint("LEFT", 8, 0)
    end
    takeAll:SetWidth(Round((name and keycap:GetWidth() + 9 or 8) + takeAllText:GetStringWidth() + 8))
end

local function TakeAll()
    for _, row in ipairs(active) do
        local slot = row.data and row.data.slotIndex
        if slot and slot > 0 and LootSlotHasItem(slot) then LootSlot(slot) end
    end
end

-- Keys reach the window only out of combat; propagation can't change during lockdown.
local function OnKeyDown(self, key)
    if InCombatLockdown() then return end
    local hotkey = db.LootUI_UseHotkey and key == db.LootUI_HotkeyName and not MODIFIERS[key]
    local handled = mode == "manual" and (key == "ESCAPE" or hotkey)
    self:SetPropagateKeyboardInput(not handled)
    if handled and hotkey then
        TakeAll()
    elseif handled then
        CloseLoot()
    end
end

local function SetKeyboard(on)
    if on and not InCombatLockdown() then
        win:SetPropagateKeyboardInput(true)
        win:EnableKeyboard(true)
        win:SetScript("OnKeyDown", OnKeyDown)
    elseif not on then
        win:SetScript("OnKeyDown", nil)
        if not InCombatLockdown() then win:EnableKeyboard(false) end
    end
end

local function ApplyLook()
    local manual, preview = mode == "manual", mode == "preview"
    local showTitle = not manual and not db.LootUI_HideTitle
    local alpha = manual and 0.5 or 0.9 * db.LootUI_BackgroundAlpha
    ShadeBackdrop(alpha)
    title:SetShown(showTitle)
    takeAll:SetShown(manual)
    close:SetShown(manual or preview)
    UpdateTakeAll()
    if manual then
        win.header = 26
    elseif showTitle or preview then
        win.header = math.max(Round(title:GetStringHeight()) + 10, preview and 24 or 0)
    else
        win.header = 0
    end
    body:SetPoint("TOPLEFT", 0, win.header)
    UpdateStrata()
end

local function SetMode(new)
    Release()
    SetPages(0)
    win.token, win.timer, win.paging, win.closing = nil, nil, nil, nil
    local changed = new ~= mode
    mode = new
    if not new then return end
    if changed then
        if new == "manual" and db.LootUI_LootUnderMouse then PositionUnderMouse() else LoadPosition() end
    end
    win:EnableMouse(new ~= "notify")
    SetKeyboard(new == "manual")
    ApplyLook()
end

local function FadeIn()
    win.target, win.closing = 1, nil
    if not win:IsShown() then
        win:SetAlpha(0)
        win:Show()
    end
end

local function FadeOut(speed)
    win.target, win.speed, win.timer, win.paging, win.closing = 0, speed, nil, nil, nil
end

local Display

local function OnUpdate(self, elapsed)
    local alpha, target = self:GetAlpha(), self.target or 0
    if alpha < target then
        alpha = math.min(target, alpha + 8 * elapsed)
        self:SetAlpha(alpha)
    elseif alpha > target then
        alpha = math.max(target, alpha - (self.speed or 4) * elapsed)
        self:SetAlpha(alpha)
    end
    if target == 0 and alpha <= 0 then return self:Hide() end
    for _, row in ipairs(active) do
        if row.fading then
            local rowAlpha = math.min(1, row:GetAlpha() + 8 * elapsed)
            row:SetAlpha(rowAlpha)
            row.fading = rowAlpha < 1 or nil
        end
    end
    local focused = IsFocused()
    if self.paging then
        if focused then return end
        self.paging = self.paging - 8 * elapsed
        for _, row in ipairs(active) do row:SetAlpha(math.max(0, self.paging)) end
        if self.paging <= 0 then
            self.paging = nil
            Release()
            Display()
        end
    elseif self.timer and not focused then
        self.timer = self.timer - elapsed
        if self.timer <= 0 then
            self.timer = nil
            if #queue > 0 then self.paging = 1 else self.closing = true end
        end
    elseif self.closing and not focused then
        FadeOut(4)
    end
end

function Display()
    if win.paging then return end
    if #queue == 0 then
        win.closing = true
        return
    end
    if mode ~= "notify" then SetMode("notify") end
    for i = #queue, 2, -1 do
        for j = 1, i - 1 do
            if Merge(queue[j], queue[i]) then table.remove(queue, i); break end
        end
    end
    for i = #queue, 1, -1 do
        for _, row in ipairs(active) do
            if Merge(row.data, queue[i]) then
                Render(row, true)
                table.remove(queue, i)
                break
            end
        end
    end
    local perPage = db.LootUI_ItemsPerPage
    SetPages(math.ceil((#queue + #active) / perPage))
    table.sort(queue, Sort)
    local fadeRows = win:IsShown() and win:GetAlpha() > 0.25
    while #active < perPage and queue[1] do
        local row = AddRow(table.remove(queue, 1))
        if fadeRows then row:SetAlpha(0); row.fading = true end
    end
    if #active == 0 then return FadeOut(4) end
    Layout()
    win.timer = 2 + #active * db.LootUI_FadeDelayPerItem
    FadeIn()
end

local function ShowList(list)
    SetMode("manual")
    for _, data in ipairs(list) do AddRow(data, not data.looted) end
    Layout()
    FadeIn()
end

local function QueueLoot(data)
    if not (windowEnabled and data and data.quantity) or mode == "manual" or mode == "preview" then return end
    queue[#queue + 1] = data
    if queueTimer then queueTimer:Cancel() end
    queueTimer = C_Timer.NewTimer(0.15, function()
        queueTimer = nil
        if mode ~= "manual" and mode ~= "preview" then Display() end
    end)
end

local function WipeQueue()
    wipe(queue)
    if queueTimer then queueTimer:Cancel(); queueTimer = nil end
end

win:Hide()
win:SetClampedToScreen(true)
win:SetMovable(true)
win:RegisterForDrag("LeftButton")
win:SetScript("OnUpdate", OnUpdate)
win:SetScript("OnShow", function(self)
    self:RegisterEvent("GLOBAL_MOUSE_UP")
    self:RegisterEvent("MODIFIER_STATE_CHANGED")
    self:RegisterEvent("PLAYER_REGEN_DISABLED")
    self:RegisterEvent("PLAYER_REGEN_ENABLED")
    if db.LootUI_ShowItemCount then self:RegisterEvent("BAG_UPDATE_DELAYED") end
    UpdateStrata()
end)
win:SetScript("OnHide", function(self)
    if mode == "manual" then CloseLoot() end
    if self:IsShown() then return end -- the whole UI was hidden
    self:SetAlpha(0)
    self:UnregisterAllEvents()
    SetMode(nil)
    SetKeyboard(false)
    errorMode = nil
end)
win:SetScript("OnEvent", function(self, event, key, down)
    if event == "GLOBAL_MOUSE_UP" then
        if not self:IsMouseOver() then return end
        if key == "RightButton" then
            if mode == "manual" then CloseLoot() end
            FadeOut(4)
        elseif key == "LeftButton" and mode == "notify" and not InCombatLockdown() then
            for _, row in ipairs(active) do
                if row:IsMouseOver() and row.data then
                    return HandleModifiedItemClick(row.data.merged and row.data.merged[1].link or row.data.link)
                end
            end
        end
    elseif event == "MODIFIER_STATE_CHANGED" then
        local hotkey = db.LootUI_UseHotkey and MODIFIERS[db.LootUI_HotkeyName]
        if mode == "manual" and down == 1 and hotkey and MODIFIERS[key] == hotkey then TakeAll() end
    elseif event == "PLAYER_REGEN_DISABLED" then
        self:SetPropagateKeyboardInput(true)
        UpdateTakeAll(true)
    elseif event == "PLAYER_REGEN_ENABLED" then
        if mode == "manual" then SetKeyboard(true) end
        UpdateTakeAll()
    elseif event == "BAG_UPDATE_DELAYED" then
        for _, row in ipairs(active) do UpdateOwned(row) end
    end
end)
win:SetScript("OnDragStart", function(self)
    if mode == "preview" then self:StartMoving() end
end)
win:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    if mode ~= "preview" then return end
    db.LootUI_PositionX = Round(self:GetLeft())
    db.LootUI_PositionY = Round(db.LootUI_GrowUpwards and self:GetBottom() or self:GetTop())
    LoadPosition()
end)
takeAll:SetScript("OnClick", TakeAll)
close:SetScript("OnClick", function()
    if mode == "manual" then CloseLoot() end
    FadeOut(8)
end)

-- Fast loot ------------------------------------------------------------------------------------------

local function FastStart()
    processed = processed or {}
    for slot = 1, GetNumLootItems() do
        if LootSlotHasItem(slot) and not processed[slot] then
            processed[slot] = true
            LootSlot(slot)
        end
    end
end

local function FastReset()
    processed = nil
    fast:SetScript("OnUpdate", nil)
end

local function FastRetry(self, elapsed)
    self.wait = self.wait - elapsed
    if self.wait <= 0 and mode ~= "manual" and mode ~= "preview" then
        self:SetScript("OnUpdate", nil)
        FastStart()
    end
end

local function FastFlag(slot, done)
    if not processed then return end
    processed[slot] = done
    if not done then
        fast.wait = 0.4
        fast:SetScript("OnUpdate", FastRetry)
    end
end

-- Maximum speed loots on LOOT_READY, Moderate waits for LOOT_OPENED so other addons can see the loot.
local function FastAuto(event, isAutoLoot)
    if isAutoLoot and (event == "LOOT_READY") == (db.FastLoot_Speed ~= 1) then FastStart() end
end

fast:SetScript("OnEvent", function(_, event, arg)
    if event == "LOOT_READY" or event == "LOOT_OPENED" then
        FastAuto(event, arg)
    elseif event == "LOOT_CLOSED" then
        FastReset()
    else
        FastFlag(arg, event == "LOOT_SLOT_CLEARED")
    end
end)

-- Loot events ----------------------------------------------------------------------------------------

local STATIC_EVENTS = {"LOOT_OPENED", "LOOT_READY", "LOOT_CLOSED", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED"}
local RESPONSE_EVENTS = {"UI_ERROR_MESSAGE", "LOOT_BIND_CONFIRM", "LOOT_SLOT_CHANGED", "LOOT_SLOT_CLEARED"}
local FAST_EVENTS = {"LOOT_READY", "LOOT_OPENED", "LOOT_CLOSED", "LOOT_SLOT_CHANGED", "LOOT_SLOT_CLEARED"}

local function Register(frame, list, on)
    for _, event in ipairs(list) do
        if on then frame:RegisterEvent(event) else frame:UnregisterEvent(event) end
    end
end

-- Chat and money events only matter around a loot session.
local function Listen(on)
    if unlistenTimer then unlistenTimer:Cancel(); unlistenTimer = nil end
    listening = on
    playerGUID = playerGUID or UnitGUID("player")
    Register(events, {"CHAT_MSG_LOOT"}, on)
    Register(events, {"CHAT_MSG_CURRENCY"}, on and not db.LootUI_ShowAllCurrencyChange)
    Register(events, {"PLAYER_MONEY"}, on and not db.LootUI_ShowAllMoneyChange)
    if not on then playerMoney = nil end
end

local function ShouldAutoLoot(isAutoLoot)
    return isAutoLoot or (db.LootUI_ForceAutoLoot and C_CVar.GetCVarBool("autoLootDefault") and not IsModifiedClick("AUTOLOOTTOGGLE"))
end

local function OnLootClosed()
    if unlistenTimer then unlistenTimer:Cancel() end
    unlistenTimer = C_Timer.NewTimer(1.5, function() unlistenTimer = nil; Listen(false) end)
    lootOpen, lootReady, fishingSound, errorMode = nil, nil, nil, nil
    current, inSlot, dirty, lootCount = {}, {}, {}, nil
    CloseLoot()
    if mode == "manual" then
        WipeQueue()
        for _, row in ipairs(active) do row:EnableMouse(false) end
        win:EnableMouse(false)
        FadeOut(8)
    end
    if watcher then watcher:Cancel(); watcher = nil end
    FastReset()
    Register(events, RESPONSE_EVENTS, false)
end

local function StartManual()
    Listen(false)
    WipeQueue()
    if watcher then watcher:Cancel() end
    watcher = C_Timer.NewTicker(1, function()
        if GetNumLootItems() <= 0 then OnLootClosed() end
    end)
end

local function RecordMoney()
    playerMoney = playerMoney or GetMoney()
end

-- Auto loot that leaves items behind (full bags, bind prompts) switches to the manual list.
local function ShowErrorList()
    local list = not errorMode and lootOpen and mode ~= "manual" and mode ~= "preview" and SortedLoot()
    if not list or list[1].looted then return end -- unlooted entries sort first
    errorMode = true
    StartManual()
    ShowList(list)
    local looted = {}
    for _, row in ipairs(active) do
        if not row.hasItem then looted[#looted + 1] = row end
    end
    if #looted == 0 then return end
    local token = {}
    win.token = token
    C_Timer.After(0.5, function()
        if win.token ~= token then return end
        for i, row in ipairs(looted) do Slide(row, (i - 1) * 0.1) end
        C_Timer.After(#looted * 0.1 + 0.5, function()
            local rest = win.token == token and SortedLoot(true)
            if rest then ShowList(rest) end
        end)
    end)
end

local function SlotCleared(slot)
    for _, row in ipairs(active) do
        if row.hasItem and row.data and row.data.slotIndex == slot then
            Slide(row, 0)
            return ShrinkToRemaining()
        end
    end
end

local function ProcessDirtySlots()
    for slot, isDirty in pairs(dirty) do
        if isDirty then
            dirty[slot] = false
            if LootSlotHasItem(slot) then
                current[slot] = SlotData(slot)
                for _, row in ipairs(active) do
                    if current[slot] and row.data and row.data.slotIndex == slot then
                        row.data = current[slot]
                        Render(row)
                    end
                end
            elseif inSlot[slot] then
                inSlot[slot] = false
                SlotCleared(slot)
            end
        end
    end
end

local function ItemCount(text)
    local count = text:match("|h|r%D-(%d[%d,%.]*)")
    return count and tonumber((count:gsub("%D", ""))) or 1
end

-- Turns a format string such as "Changed %s to %s." into an anchored pattern.
local function FormatPattern(format)
    return "^" .. format:gsub("%%%d?%$?s", "\0"):gsub("%p", "%%%0"):gsub("%z", ".+") .. "$"
end
local changedItem = CHANGED_OWN_ITEM and FormatPattern(CHANGED_OWN_ITEM)

local function OnChatLoot(text, ...)
    local guid = select(11, ...)
    if secret(text) or secret(guid) or guid ~= playerGUID then return end
    if changedItem and text:find(changedItem) then return end -- an upgrade, not new loot
    local link, name = text:match("(|c[^|]*|Hitem:[^|]*|h%[(.-)%]|h|r)")
    if not link then link, name = text:match("(|Hitem:[^|]*|h%[(.-)%]|h)") end
    local data = link and ItemData(link, 0, nil, name, ItemCount(text))
    if data then
        data.looted = true
        QueueLoot(data)
    end
end

local function OnChatCurrency(text)
    if secret(text) then return end
    local id = tonumber(text:match("|Hcurrency:(%d+)"))
    local info = id and C_CurrencyInfo.GetCurrencyInfo(id)
    if info then
        local link = text:match("(|c[^|]*|Hcurrency:.-|h.-|h|r)")
        QueueLoot(CurrencyData(id, 0, info.iconFileID, info.name, ItemCount(text), info.quality, nil, link))
    end
end

local function DisplayedCurrency(id)
    local info = C_CurrencyInfo.GetCurrencyInfo(id)
    local description = info and info.description
    if info and info.name and info.iconFileID and info.iconFileID ~= 0 and description and description ~= ""
        and not description:find("Hidden", 1, true) and not description:find("DNT", 1, true) and not HIDDEN_CURRENCIES[id] then
        return info
    end
end

local function OnCurrencyUpdate(id, _, change)
    if not id or secret(id) or secret(change) or not change or change <= 0 then return end
    if deferCurrency then
        local info = C_CurrencyInfo.GetCurrencyInfo(id)
        if info and not currencyCache[id] then currencyCache[id] = info.quantity - change end
        return
    end
    local info = DisplayedCurrency(id)
    if not info then return end
    -- Conquest and Bloody Tokens report 100x the amount when looted.
    if change > 2000 and (id == 1602 or id == 2123) then change = math.floor(change * 0.01) end
    QueueLoot(CurrencyData(id, 0, info.iconFileID, info.name, change, info.quality))
end

-- Currency changes inside PvP instances are shown once you leave.
local function OnLoadingScreen()
    local _, instanceType = GetInstanceInfo()
    if (C_PvP.IsActiveBattlefield and C_PvP.IsActiveBattlefield()) or instanceType == "arena" or instanceType == "pvp" then
        deferCurrency, currencyCache = true, currencyCache or {}
        return
    end
    deferCurrency = nil
    local cache = currencyCache
    currencyCache = nil
    for id, before in pairs(cache or {}) do
        local info = DisplayedCurrency(id)
        if info and info.quantity > before then
            QueueLoot(CurrencyData(id, 0, info.iconFileID, info.name, info.quantity - before, info.quality))
        end
    end
end

local function OnLootOpened(isAutoLoot, fromItem)
    lootOpen, dirty = true, {}
    if GetNumLootItems() == 0 then return CloseLoot() end
    Listen(true)
    Register(events, RESPONSE_EVENTS, true)
    if fromItem then PlaySound(SOUNDKIT.UI_CONTAINER_ITEM_OPEN) end
    BuildLoot()
    if not ShouldAutoLoot(isAutoLoot) then
        StartManual()
        local list = SortedLoot()
        if list then ShowList(list) end
        return
    end
    if errorMode then return end
    if mode == "manual" then
        SetMode(nil)
        win:Hide()
    end
    if watcher then watcher:Cancel(); watcher = nil end
    RecordMoney()
    if isAutoLoot then FastAuto("LOOT_OPENED", true) else FastStart() end
end

local function OnLootReady(isAutoLoot)
    lootReady, lootTime = true, time()
    if not ShouldAutoLoot(isAutoLoot) then
        playerMoney = nil
        return
    end
    if not fishingSound and IsFishingLoot() then
        fishingSound = true
        PlaySound(SOUNDKIT.FISHING_REEL_IN)
    end
    RecordMoney()
    Listen(true)
    events:RegisterEvent("UI_ERROR_MESSAGE")
    BuildLoot()
    FastAuto("LOOT_READY", true)
end

events:SetScript("OnEvent", function(self, event, ...)
    if event == "LOOT_OPENED" then
        OnLootOpened(...)
    elseif event == "LOOT_READY" then
        OnLootReady(...)
    elseif event == "LOOT_CLOSED" then
        OnLootClosed()
    elseif event == "UI_ERROR_MESSAGE" or event == "LOOT_BIND_CONFIRM" then
        if lootOpen or lootReady then ShowErrorList() end
    elseif event == "LOOT_SLOT_CHANGED" then
        local slot = ...
        if mode == "manual" and slot and not dirty[slot] then
            dirty[slot] = true
            C_Timer.After(0.1, ProcessDirtySlots)
        end
        FastFlag(slot, false)
    elseif event == "LOOT_SLOT_CLEARED" then
        local slot = ...
        if mode == "manual" and inSlot[slot] then
            inSlot[slot] = false
            SlotCleared(slot)
        end
        FastFlag(slot, true)
    elseif event == "CHAT_MSG_LOOT" or event == "CHAT_MSG_CURRENCY" then
        if (MerchantFrame and MerchantFrame:IsVisible()) or (MailFrame and MailFrame:IsVisible()) then return end
        if event == "CHAT_MSG_LOOT" then OnChatLoot(...) else OnChatCurrency(...) end
    elseif event == "PLAYER_MONEY" then
        if not playerMoney then return end
        local now = GetMoney()
        if now > playerMoney then QueueLoot(MoneyData(now - playerMoney)) end
        playerMoney = (lootOpen or lootReady or win:IsShown()) and now or nil
    elseif event == "CURRENCY_DISPLAY_UPDATE" then
        OnCurrencyUpdate(...)
    elseif event == "LOADING_SCREEN_DISABLED" then
        OnLoadingScreen()
    elseif mode ~= "manual" then -- UI scale or display size
        C_Timer.After(0.33, function() if mode ~= "manual" then LoadPosition() end end)
    end
end)

-- With "Show any money changes", every gain shows, but trades with NPCs are summed when the window closes.
local function MoneyUpdate(self, elapsed)
    self.wait = self.wait - elapsed
    if self.wait > 0 then return end
    self:SetScript("OnUpdate", nil)
    for _, interaction in ipairs(NPC_INTERACTIONS) do
        if C_PlayerInteractionManager.IsInteractingWithNpcOfType(interaction) then
            return self:RegisterEvent("PLAYER_INTERACTION_MANAGER_FRAME_HIDE")
        end
    end
    self:UnregisterEvent("PLAYER_INTERACTION_MANAGER_FRAME_HIDE")
    local now = GetMoney()
    if self.last and now > self.last then QueueLoot(MoneyData(now - self.last)) end
    self.last = now
end

money:SetScript("OnEvent", function(self, event)
    self.wait = event == "PLAYER_MONEY" and 0.2 or 0.8
    self:SetScript("OnUpdate", MoneyUpdate)
end)

-- Master loot ----------------------------------------------------------------------------------------

local function IsMasterLooter()
    if not masterAvailable then return false end
    local method, partyID, raidID = C_PartyInfo.GetLootMethod()
    if method ~= Enum.LootMethod.Masterlooter then return false end
    if raidID then return UnitIsUnit("raid" .. raidID, "player") end
    return partyID == 0 or (partyID ~= nil and UnitIsUnit("party" .. partyID, "player"))
end

local function Resolve()
    resolving = nil
    local master = IsMasterLooter()
    if master and (db.LootUI or db.FastLoot) then
        if not warned then print("|cffb8c8d1Redux: Loot|r The loot window and Fast Loot are paused while you are the loot master.") end
        warned = true
    else
        warned = nil
    end

    local enable = db.LootUI and not master
    if enable ~= windowEnabled then
        windowEnabled = enable
        Register(events, STATIC_EVENTS, enable)
        if not enable then
            Listen(false)
            Register(events, RESPONSE_EVENTS, false)
            if watcher then watcher:Cancel(); watcher = nil end
            WipeQueue()
            current, inSlot, dirty, lootCount, lootOpen, lootReady, errorMode = {}, {}, {}, nil, nil, nil, nil
            if mode ~= "preview" then win:Hide() end
        end
        -- Blizzard's loot frame stays silent while ours handles loot.
        if enable ~= (muted == true) then
            muted = enable
            Register(LootFrame, {"LOOT_OPENED", "LOOT_CLOSED"}, not enable)
        end
    end
    if listening then Listen(true) end
    local allCurrency = enable and db.LootUI_ShowAllCurrencyChange
    Register(events, {"CURRENCY_DISPLAY_UPDATE", "LOADING_SCREEN_DISABLED"}, allCurrency)
    if not allCurrency then currencyCache, deferCurrency = nil, nil end
    if enable and db.LootUI_ShowAllMoneyChange then
        if not money.last then money.last = GetMoney() end
        money:RegisterEvent("PLAYER_MONEY")
    else
        money:UnregisterAllEvents()
        money:SetScript("OnUpdate", nil)
        money.last = nil
    end

    local fastOnly = db.FastLoot and not db.LootUI and not master
    Register(fast, FAST_EVENTS, fastOnly)
    if not (fastOnly or enable) then FastReset() end
end

local function RequestResolve()
    if not resolving then
        resolving = true
        C_Timer.After(0, Resolve)
    end
end

-- Settings -------------------------------------------------------------------------------------------

function addon.ShowPreview()
    WipeQueue()
    SetMode("preview")
    for _, sample in ipairs(SAMPLES) do
        AddRow({slotType = ITEM, slotIndex = 0, questType = 0, classID = -1, subclassID = -1, owned = 99,
            quality = sample.quality, name = sample.name, icon = sample.icon, quantity = sample.quantity})
    end
    Layout()
    FadeIn()
end

function addon.ResetPosition()
    db.LootUI_PositionX, db.LootUI_PositionY = nil, nil
    if mode ~= "manual" then LoadPosition() end
end

function addon.ApplySettings()
    UpdateSizes()
    RequestResolve()
    if mode == "preview" then return addon.ShowPreview() end
    if not mode then return LoadPosition() end
    if mode ~= "manual" then LoadPosition() end
    for _, row in ipairs(active) do Render(row) end
    ApplyLook() -- before Layout, which sizes the window around the header controls
    Layout()
end

function addon.InitializeLoot(saved)
    db = saved
    UpdateSizes()
    LoadPosition()
    local master = Enum.LootMethod and Enum.LootMethod.Masterlooter
    if master and C_PartyInfo.GetAvailableLootMethods and C_EventUtils and C_EventUtils.IsEventValid("OPEN_MASTER_LOOT_LIST") then
        for _, method in ipairs(C_PartyInfo.GetAvailableLootMethods()) do
            masterAvailable = masterAvailable or method == master
        end
    end
    if masterAvailable then
        local watch = CreateFrame("Frame")
        watch:RegisterEvent("PARTY_LOOT_METHOD_CHANGED")
        watch:SetScript("OnEvent", RequestResolve)
    end
    -- Escape in combat opens the game menu instead of reaching our window; close the loot along with it.
    if ToggleGameMenu then
        hooksecurefunc("ToggleGameMenu", function()
            if mode == "manual" and win:IsShown() then CloseLoot() end
        end)
    end
    RequestResolve()
end
