if not (GetLocale() == "itIT") then return end;
local _, addon = ...
local L = addon.L;
L["Item Changed"] = "stato cambiato";   --CHANGED_OWN_ITEM
L["Epoch Mementos"] = "Ricordo dell'Era";
L["Timeless Scrolls"] = "Pergamena Senza Tempo";
L["Match Pattern Rep 1"] = "La reputazione della Brigata con \"(.+)\" è aumentata di ([%d%,]+)";   --FACTION_STANDING_INCREASED_ACCOUNT_WIDE
L["Match Pattern Rep 2"] = "La reputazione con \"(.+)\" è aumentata di ([%d%,]+)";   --FACTION_STANDING_INCREASED
