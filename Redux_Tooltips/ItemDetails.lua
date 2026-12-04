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

function addon.AddItemDetails(tooltip, data)
    if addon.db.itemID and addon.IsPrimaryTooltip(tooltip, data) then showID(tooltip, "Item ID", data.id) end
end
