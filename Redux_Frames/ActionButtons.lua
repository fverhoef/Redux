local _, addon = ...
local secret = issecretvalue or function() return false end
local overlays = {}
local events = CreateFrame("Frame")
local pending = false

local function tint(button, outOfRange)
    local overlay = overlays[button]
    if outOfRange and not overlay then
        local icon = button.icon or button.Icon
        if not icon then return end
        overlay = button:CreateTexture(nil, "BORDER", nil, -8)
        overlay:SetAllPoints(icon)
        for i = 1, icon:GetNumMaskTextures() do
            overlay:AddMaskTexture(icon:GetMaskTexture(i))
        end
        overlay:SetColorTexture(1, 0, 0, 0.55)
        overlays[button] = overlay
    end
    if overlay then overlay:SetShown(outOfRange) end
end

local function refreshButton(button)
    local slot = button.action
    local inRange
    if not secret(slot) and type(slot) == "number" and slot > 0 then
        local checks = C_ActionBar.HasRangeRequirements(slot)
        if not secret(checks) and checks then inRange = C_ActionBar.IsActionInRange(slot) end
    end
    tint(button, not secret(inRange) and inRange == false)
end

local function refresh()
    pending = false
    if addon.db.rangeColor then
        ActionBarButtonEventsFrame:ForEachFrame(refreshButton)
    end
end

events:SetScript("OnEvent", function()
    if not pending then
        pending = true
        C_Timer.After(0, refresh)
    end
end)

function addon.UpdateRangeColor()
    events:UnregisterAllEvents()
    if addon.db.rangeColor then
        for _, event in ipairs({"PLAYER_ENTERING_WORLD", "PLAYER_TARGET_CHANGED",
                "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_PAGE_CHANGED", "UPDATE_BONUS_ACTIONBAR"}) do
            events:RegisterEvent(event)
        end
        refresh()
    else
        for _, overlay in pairs(overlays) do overlay:Hide() end
    end
end

function addon.InitializeRangeColor()
    hooksecurefunc("ActionButton_UpdateRangeIndicator", function(button, checksRange, inRange)
        if not addon.db.rangeColor then return end
        if secret(checksRange) or secret(inRange) then
            tint(button, false)
        elseif checksRange ~= nil then
            tint(button, checksRange and inRange == false)
        end
    end)
    addon.UpdateRangeColor()
end
