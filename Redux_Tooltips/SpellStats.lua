local _, addon = ...
local secret = issecretvalue or function() return false end

local function plain(line)
    if not line or not line:IsShown() then return "" end
    local text = line:GetText()
    if secret(text) then return "", true end
    if type(text) ~= "string" then return "" end
    return text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")
        :gsub("–", "-"):gsub("—", "-"):gsub(" ", " "):gsub("(%d),(%d%d%d)", "%1%2")
        :gsub("(%d),(%d%d%d)", "%1%2"):lower():match("^%s*(.-)%s*$")
end

local function readableNumber(value)
    return not secret(value) and type(value) == "number"
end

local schools = {fire=true, frost=true, arcane=true, nature=true, shadow=true, holy=true,
    physical=true, bleed=true, chaos=true, frostfire=true, spellfire=true, spellshadow=true}
local number = "%d+%.?%d*"

-- Strip only known school names. The number must be immediately attached to "damage".
local function damageAmount(clause)
    local prefix, school = clause:match("^(.-)%s+(%a+)%s*$")
    if schools[school] then clause = prefix end
    clause = clause:match("^(.-)%s*$")
    local low, high = clause:match("(" .. number .. ")%s*%-%s*(" .. number .. ")$")
    if not low then low, high = clause:match("(" .. number .. ")%s+to%s+(" .. number .. ")$") end
    if low then return (tonumber(low) + tonumber(high)) / 2 end
    return tonumber(clause:match("(" .. number .. ")$"))
end

local function parseDamage(text)
    -- These descriptions need additional information to estimate damage from one cast.
    for _, phrase in ipairs({"chance", "absorb", "damage taken", "weapon damage", "damage dealt to you",
        "when struck", "when hit", "next melee", "next attack", "increases the damage", "reflect", "damage shield", "up to", "combo point"}) do
        if text:find(phrase, 1, true) then return end
    end
    local total, duration = 0, nil
    local start = 1
    while true do
        local first, last = text:find("%f[%a]damage%f[%A]", start)
        if not first then break end
        local before = text:sub(start, first - 1)
        local amount = damageAmount(before)
        if amount then
            local after = text:sub(last + 1)
            after = after:gsub("^%s+each%s+", " every ")
            if after:match("^%s+per%s+second") then after = after:gsub("^%s+per%s+second", " every 1 second") end
            after = after:gsub("^%s+every%s+second", " every 1 second")
            local interval = tonumber(after:match("^%s+every%s+(" .. number .. ")%s+sec"))
            if interval then
                local seconds = tonumber(after:match("^%s+every%s+" .. number .. "%s+sec%a*%s+for%s+(" .. number .. ")%s+sec"))
                if not seconds or interval <= 0 then return end
                amount = amount * math.floor(seconds / interval)
                duration = seconds
            elseif after:match("^%s+every") or after:match("^%s+per%s+") then
                return
            else
                duration = tonumber(after:match("^%s+over%s+(" .. number .. ")%s+sec")) or duration
            end
            total = total + amount
        end
        start = last + 1
    end
    if total > 0 then return total, duration end
end

local function manaFromPercent(id)
    if not C_Spell.GetSpellPowerCost or secret(id) or not id then return end
    local costs = C_Spell.GetSpellPowerCost(id)
    if not costs or (canaccesstable and not canaccesstable(costs)) then return end
    for _, cost in ipairs(costs) do
        if not secret(cost.type) and cost.type == Enum.PowerType.Mana and not secret(cost.cost) then
            return cost.cost
        end
    end
end

local lastHaste
local function globalCooldown(id)
    local base = 1.5
    if GetSpellBaseCooldown and not secret(id) and type(id) == "number" then
        local _, ms = GetSpellBaseCooldown(id)
        if not secret(ms) and type(ms) == "number" then base = ms / 1000 end
    end
    local haste = 0
    if UnitSpellHaste then haste = UnitSpellHaste("player") elseif GetHaste then haste = GetHaste() end
    if readableNumber(haste) then lastHaste = haste end
    haste = lastHaste or 0
    return math.max(math.min(1, base), base / math.max(0.01, 1 + haste / 100))
end

local snapshots = {}

local ownedRows = setmetatable({}, {__mode = "k"})

local function setStat(tooltip, prefix, index, label, value)
    local right = index and _G[prefix .. "Right" .. index]
    if right then
        right:SetText(value)
        right:Show()
        return index
    else
        tooltip:AddDoubleLine(label, value, 1, 0.82, 0, 1, 1, 1)
        return tooltip:NumLines()
    end
end

local function render(tooltip, id)
    if not addon.db.enabled or not addon.db.spellStats or tooltip:IsForbidden() or tooltip:IsProtected() then return end
    local locale = GetLocale()
    local name = tooltip:GetName()
    if not name or (locale ~= "enUS" and locale ~= "enGB") then return end
    if not readableNumber(id) then id = nil end
    local build = tooltip:GetPrimaryTooltipInfo()
    local rows = ownedRows[tooltip]
    if not rows or rows.build ~= build then
        rows = {build=build}
        ownedRows[tooltip] = rows
    end
    local prefix = name .. "Text"
    local cast, mana, channel, restricted, dpsRow, manaRow
    local description = {}
    for i = 2, tooltip:NumLines() do
        local left, hidden = plain(_G[prefix .. "Left" .. i])
        if left == "dps (per cast)" or (rows.dps == i and (hidden or left == "")) then
            dpsRow = i
        elseif left == "damage per mana" or (rows.mana == i and (hidden or left == "")) then
            manaRow = i
        else
            local right, hiddenRight = plain(_G[prefix .. "Right" .. i])
            restricted = restricted or hidden or hiddenRight
            for _, text in ipairs({left, right}) do
                if text:match("^instant%f[%A]") then
                    cast = 0
                elseif text:find("channeled", 1, true) or text:find("channelled", 1, true) then
                    channel = true
                    cast = tonumber(text:match("(" .. number .. ")%s*sec")) or cast
                elseif text:match("^" .. number .. "%s*sec%a*%s+cast") then
                    cast = tonumber(text:match("^(" .. number .. ")"))
                elseif text:match("^" .. number .. "%s+mana$") then
                    mana = tonumber(text:match("^(" .. number .. ")"))
                elseif text:match("^" .. number .. "%%%s+of%s+base%s+mana") then
                    mana = manaFromPercent(id)
                elseif text ~= "" and not text:match("^cooldown remaining") then
                    description[#description + 1] = text
                end
            end
        end
    end

    local damage, duration = parseDamage(table.concat(description, " "))
    if channel then cast = cast or duration end
    -- On a restricted refresh use only previously readable inputs for this exact spell rank.
    local previous = id and snapshots[id]
    if restricted and previous then
        damage = damage or previous.damage
        cast = cast or previous.cast
        mana = mana or previous.mana
    elseif id and not restricted then
        snapshots[id] = damage and {damage=damage, cast=cast, mana=mana} or nil
    end
    if not damage then return end
    if cast then
        local seconds = math.max(cast, globalCooldown(id))
        if seconds > 0 then
            rows.dps = setStat(tooltip, prefix, dpsRow, "DPS (per cast)", ("%.1f"):format(damage / seconds))
        end
    end
    if mana and mana > 0 then
        rows.mana = setStat(tooltip, prefix, manaRow, "Damage per mana", ("%.2f"):format(damage / mana))
    end
end

function addon.AddSpellStats(tooltip, data)
    if not addon.IsPrimaryTooltip(tooltip, data) then return end
    -- SetAction and cooldown rebuilds finish after the data processor. Give
    -- those paths sole ownership of action-button rows, once native lines settle.
    local info = tooltip:GetPrimaryTooltipInfo()
    if tooltip == GameTooltip and info and not secret(info.getterName) and info.getterName == "GetAction" then
        return
    end
    render(tooltip, data.id)
end

-- Action buttons can refresh through SetAction as well as TOOLTIP_DATA_UPDATE.
-- Resolve the current slot again each time so changing buttons cannot reuse another spell's stats.
local function actionStats(tooltip, slot)
    if not addon.db.enabled or not (addon.db.spellStats or addon.db.spellIcons) or not readableNumber(slot) then return end
    if tooltip:IsForbidden() or tooltip:IsProtected() then return end
    local kind, id = GetActionInfo(slot)
    if secret(kind) then return end
    if kind == "macro" and GetMacroSpell and readableNumber(id) then
        id = GetMacroSpell(id)
        if not readableNumber(id) then return end
    elseif kind ~= "spell" then
        return
    end
    addon.UpdateSpellIcon(tooltip, id)
    local lines = tooltip:NumLines()
    render(tooltip, id)
    if tooltip:NumLines() > lines and tooltip:IsShown() then tooltip:Show() end
end

function addon.InstallSpellStatsHooks()
    GameTooltip:HookScript("OnTooltipCleared", function(tooltip) ownedRows[tooltip] = nil end)
    hooksecurefunc(GameTooltip, "SetAction", actionStats)
    hooksecurefunc(GameTooltip, "RebuildFromTooltipInfo", function(tooltip)
        if not addon.db.enabled or not (addon.db.spellStats or addon.db.spellIcons) or tooltip:IsForbidden() or tooltip:IsProtected() then return end
        local info = tooltip:GetPrimaryTooltipInfo()
        if info and (not canaccesstable or canaccesstable(info)) and not secret(info.getterName) then
            local args = info.getterArgs
            if info.getterName == "GetAction" and args and (not canaccesstable or canaccesstable(args)) then
                actionStats(tooltip, args[1])
            end
        end
    end)
end
