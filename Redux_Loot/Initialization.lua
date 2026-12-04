local addonName, addon = ...

local L = {};       --Locale
local API = {};     --Custom APIs used by this addon
local DB;
local DB_PC;        --Per Character

Redux_LootGlobals = {};

addon.L = L;
addon.API = API;



local EL = CreateFrame("Frame");

local CallbackRegistry = {};
CallbackRegistry.events = {};
addon.CallbackRegistry = CallbackRegistry;

local tinsert = table.insert;
local tremove = table.remove;
local type = type;
local ipairs = ipairs;

do  --CallbackRegistry
	--[[
		callbackType:
			1. Function func(owner)
			2. Method owner:func()
	--]]

	function CallbackRegistry:Register(event, func, owner)
		if not self.events[event] then
			self.events[event] = {};
		end

		local callbackType;

		if type(func) == "string" then
			callbackType = 2;
		else
			callbackType = 1;
		end

		tinsert(self.events[event], {callbackType, func, owner})
	end
	CallbackRegistry.RegisterCallback = CallbackRegistry.Register;

	function CallbackRegistry:Trigger(event, ...)
		if self.events[event] then
			for _, cb in ipairs(self.events[event]) do
				if cb[1] == 1 then
					if cb[3] then
						cb[2](cb[3], ...);
					else
						cb[2](...);
					end
				else
					cb[3][cb[2]](cb[3], ...);
				end
			end
		end
	end

	function CallbackRegistry:RegisterSettingCallback(dbKey, func, owner)
		self:Register("SettingChanged."..dbKey, func, owner);
	end

	function CallbackRegistry:UnregisterCallback(event, callback, owner)
		if not owner then return end;

		if self.events[event] then
			local callbacks = self.events[event];
			local i = 1;
			local cb = callbacks[i];

			if type(callback) == "string" then
				while cb do
					if cb[1] == 2 and cb[2] == callback and cb[3] == owner then
						tremove(callbacks, i);
					else
						i = i + 1;
					end
					cb = callbacks[i];
				end
			else
				while cb do
					if cb[1] == 1 and cb[2] == callback and cb[3] == owner then
						tremove(callbacks, i);
					else
						i = i + 1;
					end
					cb = callbacks[i];
				end
			end
		end
	end

	function CallbackRegistry:UnregisterCallbackOwner(event, owner)
		if not owner then return end;

		if self.events[event] then
			local callbacks = self.events[event];
			local i = 1;
			local cb = callbacks[i];
			while cb do
				if cb[3] == owner then
					tremove(callbacks, i);
				else
					i = i + 1;
				end
				cb = callbacks[i];
			end
		end
	end

	function CallbackRegistry:WipeCallbacksForEvent(event)
		self.events[event] = nil;
	end
end


local function GetDBValue(dbKey)
	return DB[dbKey]
end
addon.GetDBValue = GetDBValue;

local function SetDBValue(dbKey, value, userInput)
	if DB then
		DB[dbKey] = value;
		addon.CallbackRegistry:Trigger("SettingChanged."..dbKey, value, userInput);
	end
end
addon.SetDBValue = SetDBValue;

local function GetDBBool(dbKey)
	return DB[dbKey] == true
end
addon.GetDBBool = GetDBBool;

local function FlipDBBool(dbKey)
	SetDBValue(dbKey, not GetDBBool(dbKey), true);
end
addon.FlipDBBool = FlipDBBool;


local function GetPersonalData(dbKey)
	--From SavedVariablesPerCharacter
	return DB_PC[dbKey]
end
addon.GetPersonalData = GetPersonalData;

local function SetPersonalData(dbKey, value, userInput)
	DB_PC[dbKey] = value;
end
addon.SetPersonalData = SetPersonalData;

local function GetValidOptionChoice(optionsTbl, dbKey)
	local index = GetDBValue(dbKey);
	if not (index and optionsTbl[index]) then
		index = 1;
	end
	return optionsTbl[index]
end
addon.GetValidOptionChoice = GetValidOptionChoice;


local DefaultValues = {
	LootUI = false,
		LootUI_FontSize = 12,
		LootUI_FadeDelayPerItem = 0.25,
		LootUI_ItemsPerPage = 6,
		LootUI_BackgroundAlpha = 0.5,
		LootUI_ShowItemCount = false,
		LootUI_NewTransmogIcon = true,
		LootUI_UseCustomColor = false,
		LootUI_GrowUpwards = false,
		LootUI_CombineItem = true,
		LootUI_LowFrameStrata = false,
		LootUI_HideTitle = false,
		LootUI_ShowReputation = false,
		LootUI_ShowAllMoneyChange = false,
		LootUI_ShowAllCurrencyChange = false,
		LootUI_ReplaceDefaultAlert = false,
		LootUI_ForceAutoLoot = true,
		LootUI_LootUnderMouse = false,
		LootUI_UseHotkey = true,
		LootUI_HotkeyName = "E",

	FastLoot = false,
		FastLoot_Speed = 2,
}

addon.IS_FOREVER = true
addon.IS_MODERN = true
addon.IS_CLASSIC = false
addon.IS_RETAIL = false
function addon.IsToCVersionEqualOrNewerThan(version)
    return tonumber((select(4, GetBuildInfo()))) >= version
end

EL:RegisterEvent("ADDON_LOADED")
EL:RegisterEvent("LOADING_SCREEN_DISABLED")
EL:SetScript("OnEvent", function(self, event, name)
    if event == "LOADING_SCREEN_DISABLED" then
        if DB and DB.LootUI then CallbackRegistry:Trigger(event) end
    elseif name == addonName then
        self:UnregisterEvent(event)
        Redux_LootDB = Redux_LootDB or {}
        Redux_LootDB_PC = Redux_LootDB_PC or {}
        DB, DB_PC = Redux_LootDB, Redux_LootDB_PC
        for key, default in pairs(DefaultValues) do
            if DB[key] == nil then DB[key] = default end
        end
        for key, value in pairs(DB) do
            CallbackRegistry:Trigger("SettingChanged." .. key, value)
        end
        CallbackRegistry:Trigger("DBLoaded", DB)
        addon.LootUI.TryResolveSystemStatus()
    end
end)
