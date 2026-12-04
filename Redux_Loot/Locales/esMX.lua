if not (GetLocale() == "esMX") then return end;
local _, addon = ...
local L = addon.L;
L["Item Changed"] = "pasó a ser";   --CHANGED_OWN_ITEM
L["Epoch Mementos"] = "Recuerdo de época";
L["Timeless Scrolls"] = "Pergamino intemporal";
L["Match Pattern Rep 1"] = "La reputación de tu tropa con (.+) ha aumentado ([%d%,]+)";   --FACTION_STANDING_INCREASED_ACCOUNT_WIDE
L["Match Pattern Rep 2"] = "Tu reputación con (.+) ha aumentado ([%d%,]+)";   --FACTION_STANDING_INCREASED
