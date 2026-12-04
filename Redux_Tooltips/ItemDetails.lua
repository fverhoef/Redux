local _, addon = ...
local secret = issecretvalue or function() return false end

local function hasLabel(tooltip, label)
    local prefix = tooltip:GetName() .. "TextLeft"
    for i = 2, tooltip:NumLines() do
        local line = _G[prefix .. i]
        local value = line and line:GetText()
        if not secret(value) and value == label then return true end
    end
end

local function showID(tooltip, label, id)
    if not secret(id) and type(id) == "number" and id > 0 and not hasLabel(tooltip, label) then
        tooltip:AddDoubleLine(label, tostring(id), 0.2, 0.7, 1, 1, 1, 1)
    end
end

function addon.AddSpellID(tooltip, data)
    if addon.db.spellID and addon.IsPrimaryTooltip(tooltip, data) then showID(tooltip, "Spell ID", data.id) end
end

local function stackCount(tooltip, id)
    local info = tooltip:GetPrimaryTooltipInfo()
    local args = info and info.getterArgs
    if not args or secret(args[1]) or secret(args[2]) then return 1 end
    if info.getterName == "GetBagItem" then
        local item = C_Container.GetContainerItemInfo(args[1], args[2])
        if item and not secret(item.itemID) and item.itemID == id and not secret(item.stackCount) then
            return item.stackCount or 1
        end
    elseif info.getterName == "GetInventoryItem" then
        local count = GetInventoryItemCount(args[1], args[2])
        if not secret(count) and count and count > 0 then return count end
    end
    return 1
end

function addon.AddItemDetails(tooltip, data)
    local db = addon.db
    if not (db.itemID or db.vendorPrice) or not addon.IsPrimaryTooltip(tooltip, data) then return end
    if db.itemID then showID(tooltip, "Item ID", data.id) end
    if not db.vendorPrice or secret(data.id) then return end
    local link = addon.GetTooltipItem(tooltip, data)
    if secret(link) or not link then return end
    local price, class = select(11, C_Item.GetItemInfo(link))
    if secret(price) or type(price) ~= "number" or price <= 0 then return end
    -- Legacy quivers report their ammo quantity on some inventory buttons.
    local count = not secret(class) and class == 11 and 1 or stackCount(tooltip, data.id)
    local label = SELL_PRICE or "Sell Price"
    if count > 1 then
        label = ("%s (×%d)"):format(label, count)
    elseif type(tooltip.shownMoneyFrames) == "number" and tooltip.shownMoneyFrames > 0 then
        return
    end
    if not hasLabel(tooltip, label) then
        tooltip:AddDoubleLine(label, C_CurrencyInfo.GetCoinTextureString(price * count), 1, 1, 1, 1, 1, 1)
    end
end
