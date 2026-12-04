local _, addon = ...
local secret = issecretvalue or function() return false end

local function plain(line)
    if not line then return "" end
    local text = line:GetText()
    if secret(text) or type(text) ~= "string" then return "" end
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

local function globalCooldown(id)
    local base = 1.5
    if GetSpellBaseCooldown and not secret(id) and type(id) == "number" then
        local _, ms = GetSpellBaseCooldown(id)
        if not secret(ms) and type(ms) == "number" then base = ms / 1000 end
    end
    local haste = 0
    if UnitSpellHaste then haste = UnitSpellHaste("player") elseif GetHaste then haste = GetHaste() end
    if not readableNumber(haste) then return end
    return math.max(math.min(1, base), base / math.max(0.01, 1 + haste / 100))
end

function addon.AddSpellStats(tooltip, data)
    if not addon.db.spellStats or not addon.IsPrimaryTooltip(tooltip, data) then return end
    local locale = GetLocale()
    if locale ~= "enUS" and locale ~= "enGB" then return end
    local prefix = tooltip:GetName() .. "Text"
    local cast, mana, channel
    local description = {}
    for i = 2, tooltip:NumLines() do
        for _, side in ipairs({"Left", "Right"}) do
            local text = plain(_G[prefix .. side .. i])
            if text == "dps (per cast)" or text == "damage per mana" then return end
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
                mana = manaFromPercent(data.id)
            elseif text ~= "" then
                description[#description + 1] = text
            end
        end
    end
    local damage, duration = parseDamage(table.concat(description, " "))
    if not damage then return end
    if channel then cast = cast or duration end
    local gcd = globalCooldown(data.id)
    if cast and gcd and math.max(cast, gcd) > 0 then
        tooltip:AddDoubleLine("DPS (per cast)", ("%.1f"):format(damage / math.max(cast, gcd)), 1, 0.82, 0, 1, 1, 1)
    end
    if mana and mana > 0 then
        tooltip:AddDoubleLine("Damage per mana", ("%.2f"):format(damage / mana), 1, 0.82, 0, 1, 1, 1)
    end
end
