local _, suite = ...
Redux = suite
suite.modules = {}

local overview = CreateFrame("Frame")
local title = overview:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
title:SetPoint("TOPLEFT", 16, -16)
title:SetText("Redux")
local previous = title
local category = Settings.RegisterCanvasLayoutCategory(overview, "Redux")
Settings.RegisterAddOnCategory(category)

local function showOptionHelp(widget)
    if not widget.reduxHelp then return end
    GameTooltip:SetOwner(widget, "ANCHOR_RIGHT")
    GameTooltip:SetText(widget.reduxHelpTitle)
    GameTooltip:AddLine(widget.reduxHelp, 1, 1, 1, true)
    GameTooltip:Show()
end

local function hideOptionHelp(widget)
    if GameTooltip:IsOwned(widget) then GameTooltip:Hide() end
end

function suite:SetOptionTooltip(widget, title, description)
    widget.reduxHelpTitle, widget.reduxHelp = title, description
    if widget.reduxHelpHooked then return end
    widget.reduxHelpHooked = true
    if widget.SetMotionScriptsWhileDisabled then widget:SetMotionScriptsWhileDisabled(true) end
    widget:HookScript("OnEnter", showOptionHelp)
    widget:HookScript("OnLeave", hideOptionHelp)
    widget:HookScript("OnHide", hideOptionHelp)
end

function suite:SetChoiceTooltip(choice, title, description)
    choice:SetTooltip(function(tooltip)
        tooltip:SetText(title)
        tooltip:AddLine(description, 1, 1, 1, true)
    end)
end

-- Modules supply their own settings frame and own their saved variables.
function suite:RegisterModule(id, title, panel)
    assert(not self.modules[id], "Duplicate Redux module: " .. id)
    local child = Settings.RegisterCanvasLayoutSubcategory(category, panel, title)
    self.modules[id] = child
    local button = CreateFrame("Button", nil, overview, "UIPanelButtonTemplate")
    button:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", 0, -12)
    button:SetSize(180, 24)
    button:SetText(title)
    button:SetScript("OnClick", function() Settings.OpenToCategory(child:GetID()) end)
    self:SetOptionTooltip(button, title, "Open settings for Redux: " .. title .. ".")
    previous = button
    return child
end

SLASH_REDUX1 = "/redux"
SlashCmdList.REDUX = function()
    Settings.OpenToCategory(category:GetID())
end
