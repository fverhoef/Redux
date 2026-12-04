local _, addon = ...
local secret = issecretvalue or function() return false end
local mode, lastEndMS, totalMS
local font, size, flags, baseColor
local suffixColor

function addon.TimerColor(key)
    local color = addon.db[key] or (key == "timerColor" and baseColor) or {1, 0.2, 0.2}
    return unpack(color)
end

function addon.UpdateTimerStyle()
    local timer = PlayerCastingBarFrame.CastTimeText
    timer:SetFont(font, tonumber(addon.db.timerSize) or size, flags)
    local r, g, b = addon.TimerColor("timerColor")
    timer:SetTextColor(r, g, b, baseColor[4])
    r, g, b = addon.TimerColor("pushbackColor")
    suffixColor = string.format("|cff%02x%02x%02x", math.floor(r*255+0.5), math.floor(g*255+0.5), math.floor(b*255+0.5))
    PlayerCastingBarFrame:UpdateCastTimeText()
end

local function readEndMS(kind)
    local query = kind == "cast" and UnitCastingInfo or UnitChannelInfo
    local finish = select(5, query("player"))
    if not secret(finish) and type(finish) == "number" then return finish end
end

local function begin(kind)
    mode, lastEndMS, totalMS = kind, nil, 0
    if kind then lastEndMS = readEndMS(kind) end
end

local function updateDelay(bar, kind)
    if not addon.db.castPushback or mode ~= kind then return end
    local finish = readEndMS(kind)
    if finish and lastEndMS then
        local delta = kind == "cast" and (finish - lastEndMS) or (lastEndMS - finish)
        totalMS = totalMS + math.max(0, delta)
    end
    lastEndMS = finish
    bar:UpdateCastTimeText()
end

function addon.UpdatePushback()
    local bar = PlayerCastingBarFrame
    local kind
    if addon.db.castPushback and bar.unit == "player" then
        if bar.casting then kind = "cast" elseif bar.channeling then kind = "channel" end
    end
    begin(kind)
    bar:UpdateCastTimeText()
end

function addon.InitializePushback()
    local bar = PlayerCastingBarFrame
    font, size, flags = bar.CastTimeText:GetFont()
    baseColor = {bar.CastTimeText:GetTextColor()}
    addon.UpdateTimerStyle()
    hooksecurefunc(bar, "HandleCastStart", function(_, event)
        local kind
        if addon.db.castPushback and bar.unit == "player" then
            if event == "UNIT_SPELLCAST_START" then kind = "cast"
            elseif event == "UNIT_SPELLCAST_CHANNEL_START" then kind = "channel" end
        end
        begin(kind)
        bar:UpdateCastTimeText()
    end)
    hooksecurefunc(bar, "HandleCastDelayed", function(self) updateDelay(self, "cast") end)
    hooksecurefunc(bar, "HandleChannelUpdateDelayed", function(self) updateDelay(self, "channel") end)
    hooksecurefunc(bar, "UpdateCastTimeText", function(self)
        if not addon.db.castPushback or self.unit ~= "player" or not mode or totalMS <= 0 then return end
        if (mode == "cast" and not self.casting) or (mode == "channel" and not self.channeling) then return end
        local timer = self.CastTimeText
        if timer and timer:IsShown() then
            local text = timer:GetText()
            local sign = mode == "cast" and "+" or "-"
            timer:SetFormattedText("%s %s(%s%.1fs)|r", text, suffixColor, sign, totalMS / 1000)
        end
    end)
    addon.UpdatePushback()
end
