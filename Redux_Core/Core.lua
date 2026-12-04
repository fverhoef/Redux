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
    previous = button
    return child
end

SLASH_REDUX1 = "/redux"
SlashCmdList.REDUX = function()
    Settings.OpenToCategory(category:GetID())
end
