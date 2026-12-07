local _, addon = ...
local events = CreateFrame("Frame")
local current, currentGUID
local bankOpen = false
local isSecret = issecretvalue or function() return false end

-- Replace a snapshot only after every slot in the requested containers is readable.
local function scan(containers)
    local counts = {}
    for _, bag in ipairs(containers) do
        local slots = C_Container.GetContainerNumSlots(bag)
        if not slots or slots == 0 then return end
        for slot = 1, slots do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info then
                local id, quantity = info.itemID, info.stackCount
                if isSecret(id) or isSecret(quantity) or not id or not quantity then return end
                counts[id] = (counts[id] or 0) + quantity
            end
        end
    end
    return counts
end

local function snapshot()
    if not current then return end
    local bags = {0}
    for bag = 1, NUM_BAG_SLOTS or 4 do
        if C_Container.GetContainerNumSlots(bag) > 0 then bags[#bags + 1] = bag end
    end
    local reagent = Enum.BagIndex.ReagentBag
    if (NUM_REAGENTBAG_SLOTS or 0) > 0 and reagent and C_Container.GetContainerNumSlots(reagent) > 0 then
        bags[#bags + 1] = reagent
    end
    if KEYRING_CONTAINER and C_Container.GetContainerNumSlots(KEYRING_CONTAINER) > 0 then
        bags[#bags + 1] = KEYRING_CONTAINER
    end
    local counts = scan(bags)
    if counts then current.bags = counts end
    if not bankOpen then return end

    local bankType = Enum.BankType.Character
    if C_Bank.CanViewBank and not C_Bank.CanViewBank(bankType) then return end
    local tabs = C_Bank.FetchPurchasedBankTabIDs and C_Bank.FetchPurchasedBankTabIDs(bankType)
    if not C_Bank.FetchPurchasedBankTabIDs then
        tabs = {}
        for bag = Enum.BagIndex.CharacterBankTab_1 or 6, Enum.BagIndex.CharacterBankTab_9 or Enum.BagIndex.CharacterBankTab_6 or 11 do
            if C_Container.GetContainerNumSlots(bag) > 0 then tabs[#tabs + 1] = bag end
        end
    end
    if tabs and #tabs > 0 then
        local containers = {}
        local first = Enum.BagIndex.CharacterBankTab_1
        local equipment = Enum.BagIndex.Characterbanktab
        local usesBags = C_Bank.ShouldUsePlayerBagsInBank and C_Bank.ShouldUsePlayerBagsInBank()
        for _, bag in ipairs(tabs) do
            local emptySlot = usesBags and first and equipment and bag > first
                and C_Container.GetContainerNumSlots(first) > 0 and C_Container.GetContainerNumSlots(bag) == 0
                and not C_Container.GetContainerItemID(equipment, bag - first + 1)
            if not emptySlot then containers[#containers + 1] = bag end
        end
        counts = scan(containers)
        if counts then current.bank = counts end
    end
end

local function identify()
    currentGUID = UnitGUID("player")
    -- Forever names are a first name and a surname.
    local name, surname = UnitName("player")
    if not currentGUID or not name then return end
    local records = addon.db.characters
    current = records[currentGUID] or {}
    records[currentGUID] = current
    current.name = (type(surname) == "string" and surname ~= "") and (name .. " " .. surname) or name
    current.bagsAt, current.bankAt = nil, nil
end

function addon.UpdateTracking()
    events:UnregisterAllEvents()
    if not (addon.db.enabled and addon.db.itemCounts) then return end
    for _, event in ipairs({"PLAYER_ENTERING_WORLD", "BAG_UPDATE_DELAYED", "BANKFRAME_OPENED", "BANKFRAME_CLOSED"}) do
        events:RegisterEvent(event)
    end
    if IsLoggedIn() then
        identify()
        bankOpen = C_Bank.CanViewBank and C_Bank.CanViewBank(Enum.BankType.Character)
        snapshot()
    end
end

events:SetScript("OnEvent", function(_, event)
    if event == "BANKFRAME_CLOSED" then bankOpen = false; return end
    if event == "PLAYER_ENTERING_WORLD" then identify() end
    if event == "BANKFRAME_OPENED" then bankOpen = true end
    snapshot()
end)

-- Insert during line rendering so Blizzard retains ownership of sockets, prices,
-- right-hand columns, and the line indices used by other tooltip extensions.
local movedLevel = setmetatable({}, {__mode = "k"})

-- Some Forever tooltip frames expose tooltip data without the GameTooltip item accessor.
function addon.GetTooltipItem(tooltip, data)
    local link = data.hyperlink
    if not isSecret(link) and type(link) == "string" then return link end
    if tooltip.GetItem then
        local _, displayed = tooltip:GetItem()
        if not isSecret(displayed) and type(displayed) == "string" then return displayed end
    end
    local guid = data.guid
    if not isSecret(guid) and guid and C_Item.GetItemLinkByGUID then
        link = C_Item.GetItemLinkByGUID(guid)
        if not isSecret(link) and type(link) == "string" then return link end
    end
    local id = data.id
    if not isSecret(id) and type(id) == "number" and id > 0 then return id end
end

local function afterItemTitle(tooltip, line)
    if not addon.db.itemLevel or not addon.db.enabled or tooltip:IsForbidden() or tooltip:NumLines() ~= 1 then return end
    movedLevel[tooltip] = nil
    local info = tooltip:GetProcessingTooltipInfo()
    if not info or info ~= tooltip:GetPrimaryTooltipInfo() then return end
    local data = info.tooltipData
    if not data or not addon.IsPrimaryTooltip(tooltip, data) or isSecret(data.type)
        or data.type ~= Enum.TooltipDataType.Item or not data.lines or data.lines[1] ~= line then return end
    local link = addon.GetTooltipItem(tooltip, data)
    if isSecret(link) or not link then return end
    local equippable = C_Item.IsEquippableItem(link)
    if isSecret(equippable) or not equippable then return end
    local level = C_Item.GetDetailedItemLevelInfo(link)
    if isSecret(level) or not level or level < 1 then return end

    local label = ITEM_LEVEL:format(level)
    local levelType = Enum.TooltipDataLineType and Enum.TooltipDataLineType.ItemLevel
    for i = 2, #data.lines do
        local row = data.lines[i]
        if not canaccesstable or canaccesstable(row) then
            local raw, kind = row.leftText, row.type
            if not isSecret(raw) and type(raw) == "string" then
                local plain = raw:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
                if (levelType and not isSecret(kind) and kind == levelType) or plain == label then
                    label = raw
                    movedLevel[tooltip] = row
                    break
                end
            end
        end
    end
    tooltip:AddLine(label, 1, 0.82, 0)
end

local function skipMovedLevel(tooltip, line)
    if movedLevel[tooltip] == line then
        movedLevel[tooltip] = nil
        return true
    end
end

-- "?" when the container was never scanned, nil when it holds none of the item.
local function countText(record, key, id)
    if not record[key] then return "?" end
    local count = record[key][id] or 0
    return count > 0 and tostring(count) or nil
end

-- Records saved before surnames were read joined the two names with a dash.
local function displayName(record)
    return ((record.name or "?"):gsub("%-", " "))
end

local function itemTooltip(tooltip, data)
    if not addon.IsPrimaryTooltip(tooltip, data) then return end
    local db = addon.db
    if not db.itemCounts then return end
    local id = data.id
    if not current or isSecret(id) or type(id) ~= "number" then return end

    local bags = countText(current, "bags", id)
    if bags then tooltip:AddDoubleLine("Bags", bags, 1, 1, 1, 1, 1, 1) end
    local bankCount = current.bank and current.bank[id]
    if not current.bank then
        tooltip:AddDoubleLine("Bank", "Visit your bank", 1, 1, 1, 1, 1, 1)
    elseif bankCount and bankCount > 0 then
        tooltip:AddDoubleLine("Bank", tostring(bankCount), 1, 1, 1, 1, 1, 1)
    end
    if not db.altCounts then return end
    local matches = {}
    for guid, record in pairs(db.characters) do
        if guid ~= currentGUID and ((record.bags and record.bags[id]) or (record.bank and record.bank[id])) then
            matches[#matches + 1] = record
        end
    end
    table.sort(matches, function(a, b) return displayName(a) < displayName(b) end)
    for _, record in ipairs(matches) do
        local parts = {}
        for _, place in ipairs({{"bags", "Bags "}, {"bank", "Bank "}}) do
            local count = countText(record, place[1], id)
            if count then parts[#parts + 1] = place[2] .. count end
        end
        tooltip:AddDoubleLine(displayName(record), table.concat(parts, " / "), 0.8, 0.8, 0.8, 1, 1, 1)
    end
end

function addon.InitializeInventory()
    if type(addon.db.characters) ~= "table" then addon.db.characters = {} end
    addon.UpdateTracking()
    TooltipDataProcessor.AddLinePostCall(TooltipDataProcessor.AllTypes, afterItemTitle)
    TooltipDataProcessor.AddLinePreCall(TooltipDataProcessor.AllTypes, skipMovedLevel)
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, itemTooltip)
end
