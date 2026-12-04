local _, addon = ...
local L = addon.L;
local LootUI = addon.LootUI; ---@class LootUISystem
local MainFrame = LootUI.MainFrame;
local FastLoot = LootUI.FastLoot;
local EventListeners = LootUI.EventListeners;


local ENABLE_MODULE = nil;
local STOCK_UI_MUTED = false;
local IS_RESOLVING_SYSTEM_STATUS = false;


local function ResolveSystemStatus()
	LootUI.UpdateMasterLooter();

	local isLootUIEnabled = addon.GetDBBool("LootUI");
	local isPlayerMasterLooter = LootUI.IsMasterLooter();

	if isLootUIEnabled and not isPlayerMasterLooter then
		ENABLE_MODULE = true;

		EventListeners:Enable();

		if MainFrame.Init then
			MainFrame:Init();
		end

		MainFrame:OnUIScaleChanged();
	else
		if (ENABLE_MODULE or ENABLE_MODULE == nil) and isLootUIEnabled and isPlayerMasterLooter then
			addon.API.PrintMessage(L["Loot Feature Disabled For Master Loot Format"]:format(L["ModuleName LootUI"]));
		end

		ENABLE_MODULE = false;

		EventListeners:Disable();
		MainFrame:Disable();
	end

	if ENABLE_MODULE then
		if not STOCK_UI_MUTED then
			STOCK_UI_MUTED = true;
			LootFrame:UnregisterEvent("LOOT_OPENED");
			LootFrame:UnregisterEvent("LOOT_CLOSED");
		end

		if addon.GetDBBool("LootUI_ReplaceDefaultAlert") then
			EventListeners.Primary:ListenAlertSystemEvent(true);
		else
			EventListeners.Primary:ListenAlertSystemEvent(false);
		end
	else
		if STOCK_UI_MUTED then
			STOCK_UI_MUTED = false;
			if not C_AddOns.IsAddOnLoaded("Xloot") then
				LootFrame:RegisterEvent("LOOT_OPENED");
				LootFrame:RegisterEvent("LOOT_CLOSED");
			end
		end

		if not MainFrame.inEditMode then
			MainFrame:Disable();
		end
	end

	FastLoot:ResolveSystemStatus();
end

local function TryResolveSystemStatus()
	if not IS_RESOLVING_SYSTEM_STATUS then
		IS_RESOLVING_SYSTEM_STATUS = true;
		C_Timer.After(0, function()
			IS_RESOLVING_SYSTEM_STATUS = false;
			ResolveSystemStatus();
		end);
	end
end
LootUI.TryResolveSystemStatus = TryResolveSystemStatus;

