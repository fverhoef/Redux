local _, addon = ...
local API = addon.API;
local L = addon.L;
local CallbackRegistry = addon.CallbackRegistry;

local tonumber = tonumber;
local match = string.match;
local format = string.format;
local gsub = string.gsub;
local find = string.find;
local tinsert = table.insert;
local tremove = table.remove;
local floor = math.floor;
local sqrt = math.sqrt;
local time = time;
local unpack = unpack;
local GetCVarBool = C_CVar.GetCVarBool;
local CreateFrame = CreateFrame;
local securecallfunction = securecallfunction;

local function Nop(...)
end
API.Nop = Nop;


--Midnight
local issecretvalue = issecretvalue or function(_) return false end;
local canaccessvalue = canaccessvalue or function(_) return true end;
API.Secret_IsSecret = issecretvalue;

local function Secret_CanAccess(v)
	return canaccessvalue(v) and v ~= nil
end
API.Secret_CanAccess = Secret_CanAccess;

function API.Secret_CanAccessValues(...)
	if select("#", ...) == 0 then
		return false
	end

	local v;

	for i = 1, select("#", ...) do
		v = select(i, ...);
		if not Secret_CanAccess(v) then
			return false
		end
	end

	return true
end


do  -- Table
	local function Mixin(object, ...)
		for i = 1, select("#", ...) do
			local mixin = select(i, ...)
			for k, v in pairs(mixin) do
				object[k] = v;
			end
		end
		return object
	end
	API.Mixin = Mixin;

	local function CreateFromMixins(...)
		return Mixin({}, ...)
	end
	API.CreateFromMixins = CreateFromMixins;


	local function RemoveValueFromList(tbl, v)
		for i = 1, #tbl do
			if tbl[i] == v then
				tremove(tbl, i);
				return true
			end
		end
	end
	API.RemoveValueFromList = RemoveValueFromList;


	local function ReverseList(list)
		if not list then return end;
		local tbl = {};
		local n = 0;
		for i = #list, 1, -1 do
			n = n + 1;
			tbl[n] = list[i];
		end
		return tbl
	end
	API.ReverseList = ReverseList;

	local function CopyTable(tbl)
		--Blizzard TableUtil.lua
		if not tbl then return; end;
		local copy = {};
		for k, v in pairs(tbl) do
			if type(v) == "table" then
				copy[k] = CopyTable(v);
			else
				copy[k] = v;
			end
		end
		return copy;
	end
	API.CopyTable = CopyTable;
end

do  -- String
	local function GetCreatureIDFromGUID(guid)
		local id = match(guid, "Creature%-0%-%d*%-%d*%-%d*%-(%d*)");
		if id then
			return tonumber(id)
		end
	end
	API.GetCreatureIDFromGUID = GetCreatureIDFromGUID;

	local function GetVignetteIDFromGUID(guid)
		local id = match(guid, "Vignette%-0%-%d*%-%d*%-%d*%-(%d*)");
		if id then
			return tonumber(id)
		end
	end
	API.GetVignetteIDFromGUID = GetVignetteIDFromGUID;

	local function GetWaypointFromText(text)
		local uiMapID, x, y = match(text, "|Hworldmap:(%d*):(%d*):(%d*)|h");
		if uiMapID and x and y then
			return tonumber(uiMapID), tonumber(x), tonumber(y)
		end
	end
	API.GetWaypointFromText = GetWaypointFromText;


	local UnitGUID = UnitGUID;

	local function GetUnitCreatureID(unit)
		local guid = UnitGUID(unit);
		if guid then
			return GetCreatureIDFromGUID(guid)
		end
	end
	API.GetUnitCreatureID = GetUnitCreatureID;

	local ValidUnitTypes = {
		Creature = true,
		Pet = true,
		GameObject = true,
		Vehicle = true,
	};

	local function GetUnitIDGeneral(unit)
		local guid = UnitGUID(unit);
		if API.Secret_CanAccess(guid) then
			local unitType, id = match(guid, "(%a+)%-0%-%d*%-%d*%-%d*%-(%d*)");
			if id and unitType and ValidUnitTypes[unitType] then
				return tonumber(id)
			end
		end
	end
	API.GetUnitIDGeneral = GetUnitIDGeneral;

	local function GetObjectByKey(tbl, objNameKey, showTrace)
		local obj = tbl;
		for k in string.gmatch(objNameKey, "%w+") do
			obj = obj[k];
			if not obj then
				if showTrace then
					API.PrintMessage(string.format("Failed to find %s (stopped at %s)", objNameKey, k));
				end
				return;
			end
		end
		return obj;
	end

	---Get object via string "_G.Key1.Key2..."
	---@param objNameKey string "Key1.Key2..."
	---@param showTrace boolean? If true, show where it fails
	function API.GetGlobalObject(objNameKey, showTrace)
		return GetObjectByKey(_G, objNameKey, showTrace);
	end

	---Get object via string "addon.Key1.Key2..."
	---@param objNameKey string "Key1.Key2..."
	---@param showTrace boolean? If true, show where it fails
	function API.GetPrivateObject(objNameKey, showTrace)
		return GetObjectByKey(addon, objNameKey, showTrace);
	end

	local function JoinText(delimiter, l, r)
		if l and r then
			return l..delimiter..r
		else
			return l or r
		end
	end
	API.JoinText = JoinText;


	function API.StringTrim(text)
		if text then
			text = gsub(text, "^(%s+)", "");
			text = gsub(text, "(%s+)$", "");
			if text ~= "" then
				return text
			end
		end
	end

	function API.FormatLabelAndText(label, text)
		if not text then text = ""; end
		if not label then label = "Unknown Label"; end
		return label..L["Colon With Space"]..text
	end

	local UnitName = UnitName;

	function API.Secret_GetUnitName(unit)
		local name = UnitName(unit);
		if canaccessvalue(name) and name and name ~= "" then
			return name
		end
	end


	API.StripHyperlinks = C_StringUtil and C_StringUtil.StripHyperlinks or StripHyperlinks;
end

do  -- Math
	local function Clamp(value, min, max)
		if value > max then
			return max
		elseif value < min then
			return min
		end
		return value
	end
	API.Clamp = Clamp;

	local function Lerp(startValue, endValue, amount)
		return (1 - amount) * startValue + amount * endValue;
	end
	API.Lerp = Lerp;

	local function GetPointsDistance2D(x1, y1, x2, y2)
		return sqrt( (x1 - x2)*(x1 - x2) + (y1 - y2)*(y1 - y2))
	end
	API.GetPointsDistance2D = GetPointsDistance2D;

	local function Round(n)
		return floor(n + 0.5);
	end
	API.Round = Round;

	local function RoundCoord(n)
		return floor(n * 1000 + 0.5) * 0.001
	end
	API.RoundCoord = RoundCoord;

	local function Saturate(value)
		return Clamp(value, 0.0, 1.0);
	end

	local function DeltaLerp(startValue, endValue, amount, timeSec)
		return Lerp(startValue, endValue, Saturate(amount * timeSec * 60.0));
	end
	API.DeltaLerp = DeltaLerp;
end

do  -- Color
	local ColorSwatches = {
		SelectionBlue = {12, 105, 216},
		SmoothGreen = {124, 197, 118},
		WarningRed = {212, 100, 28}, --228, 13, 14  248, 81, 73
	};

	for _, swatch in pairs(ColorSwatches) do
		swatch[1] = swatch[1]/255;
		swatch[2] = swatch[2]/255;
		swatch[3] = swatch[3]/255;
	end

	local function GetColorByName(colorName)
		if ColorSwatches[colorName] then
			return unpack(ColorSwatches[colorName])
		else
			return 1, 1, 1
		end
	end
	API.GetColorByName = GetColorByName;


	-- Make Rare and Epic brighter (use the color in Narcissus)
	local ITEM_QUALITY_COLORS = ITEM_QUALITY_COLORS;
	local QualityColors = {};
	QualityColors[1] = CreateColor(0.92, 0.92, 0.92, 1);
	QualityColors[3] = CreateColor(105/255, 158/255, 255/255, 1);
	QualityColors[4] = CreateColor(185/255, 83/255, 255/255, 1);

	local function GetItemQualityColor(quality)
		if QualityColors[quality] then
			return QualityColors[quality]
		else
			return ITEM_QUALITY_COLORS[quality].color
		end
	end
	API.GetItemQualityColor = GetItemQualityColor;


	local function IsWarningColor(r, g, b)
		--Used to determine if the tooltip fontstring is red, which indicates there is a requirement you don't meet
		return (r > 0.99 and r <= 1) and (g > 0.1254 and g < 0.1255) and (b > 0.1254 and b < 0.1255)
	end
	API.IsWarningColor = IsWarningColor;


	local function SetTextColorByGlobal(fontString, colorMixin)
		local r, g, b;
		if colorMixin then
			r, g, b = colorMixin:GetRGB();
		else
			r, g, b = 1, 1, 1;
		end
		fontString:SetTextColor(r, g, b);
	end
	API.SetTextColorByGlobal = SetTextColorByGlobal;
end

do  -- Time
	local D_DAYS = D_DAYS or "%d |4Day:Days;";
	local D_HOURS = D_HOURS or "%d |4Hour:Hours;";
	local D_MINUTES = D_MINUTES or "%d |4Minute:Minutes;";
	local D_SECONDS = D_SECONDS or "%d |4Second:Seconds;";

	local DAYS_ABBR = DAYS_ABBR or "%d |4Day:Days;"
	local HOURS_ABBR = HOURS_ABBR or "%d |4Hr:Hr;";
	local MINUTES_ABBR = MINUTES_ABBR or "%d |4Min:Min;";
	local SECONDS_ABBR = SECONDS_ABBR or "%d |4Sec:Sec;";

	local SHOW_HOUR_BELOW_DAYS = 3;
	local SHOW_MINUTE_BELOW_HOURS = 12;
	local SHOW_SECOND_BELOW_MINUTES = 10;
	local COLOR_RED_BELOW_SECONDS = 43200;

	local function BakePlural(number, singularPlural)
		singularPlural = gsub(singularPlural, ";", "");

		if number > 1 then
			return format(gsub(singularPlural, "|4[^:]*:", ""), number);
		else
			singularPlural = gsub(singularPlural, ":.*", "");
			singularPlural = gsub(singularPlural, "|4", "");
			return format(singularPlural, number);
		end
	end

	local function FormatTime(t, pattern, bakePluralEscapeSequence)
		if bakePluralEscapeSequence then
			return BakePlural(t, pattern);
		else
			return format(pattern, t);
		end
	end

	local function SecondsToTime(seconds, abbreviated, partialTime, bakePluralEscapeSequence, colorized)
		--partialTime: Stop processing if the remaining units don't really matter. e.g. to display the remaining time of an event when there are still days left
		--bakePluralEscapeSequence: Convert EcsapeSequence like "|4Sec:Sec;" to its result so it can be sent to chat
		local intialSeconds = seconds;
		local timeString = "";
		local isComplete = false;
		local days = 0;
		local hours = 0;
		local minutes = 0;

		if seconds >= 86400 then
			days = floor(seconds / 86400);
			seconds = seconds - days * 86400;

			local dayText = FormatTime(days, (abbreviated and DAYS_ABBR) or D_DAYS, bakePluralEscapeSequence);
			timeString = dayText;

			if partialTime and days >= SHOW_HOUR_BELOW_DAYS then
				isComplete = true;
			end
		end

		if not isComplete then
			hours = floor(seconds / 3600);
			seconds = seconds - hours * 3600;

			if hours > 0 then
				local hourText = FormatTime(hours, (abbreviated and HOURS_ABBR) or D_HOURS, bakePluralEscapeSequence);
				if timeString == "" then
					timeString = hourText;
				else
					timeString = timeString.." "..hourText;
				end

				if partialTime and hours >= SHOW_MINUTE_BELOW_HOURS then
					isComplete = true;
				end
			else
				if timeString ~= "" and partialTime then
					isComplete = true;
				end
			end
		end

		if partialTime and days > 0 then
			isComplete = true;
		end

		if not isComplete then
			minutes = floor(seconds / 60);
			seconds = seconds - minutes * 60;

			if minutes > 0 then
				local minuteText = FormatTime(minutes, (abbreviated and MINUTES_ABBR) or D_MINUTES, bakePluralEscapeSequence);
				if timeString == "" then
					timeString = minuteText;
				else
					timeString = timeString.." "..minuteText;
				end
				if partialTime and (minutes >= SHOW_SECOND_BELOW_MINUTES or hours > 0) then
					isComplete = true;
				end
			else
				if timeString ~= "" and partialTime then
					isComplete = true;
				end
			end
		end

		if (not isComplete) and seconds > 0 then
			seconds = floor(seconds);
			local secondText = FormatTime(seconds, (abbreviated and SECONDS_ABBR) or D_SECONDS, bakePluralEscapeSequence);
			if timeString == "" then
				timeString = secondText;
			else
				timeString = timeString.." "..secondText;
			end
		end

		if colorized and partialTime and intialSeconds < COLOR_RED_BELOW_SECONDS and not bakePluralEscapeSequence then
			--WARNING_FONT_COLOR
			timeString = "|cffff4800"..timeString.."|r";
		end

		return timeString
	end
	API.SecondsToTime = SecondsToTime;

	local function SecondsToClock(seconds, alwaysTwoDigits)
		--Clock: 00:00
		if seconds >= 3600 then
			return format("%s:%02d:%02d", floor(seconds / 3600), floor((seconds - 3600 * floor(seconds / 3600)) / 60), floor(seconds % 60))
		else
			if alwaysTwoDigits then
				return format("%02d:%02d", floor(seconds / 60), floor(seconds % 60))
			else
				return format("%s:%02d", floor(seconds / 60), floor(seconds % 60))
			end
		end
	end
	API.SecondsToClock = SecondsToClock;

	--Unix Epoch is in UTC
	local MonthDays = {
		31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31,
	};

	local function IsLeapYear(year)
		return year % 400 == 0 or (year % 4 == 0 and year % 100 ~= 0)
	end

	local function GetFebruaryDays(year)
		if IsLeapYear(year) then
			return 29
		else
			return 28
		end
	end

	local function IsLeftTimeFuture(time1, time2, i)
		if not time1[i] then return false end;

		if time1[i] > time2[i] then
			return true;
		elseif time1[i] == time2[i] then
			return IsLeftTimeFuture(time1, time2, i + 1);
		else
			return false
		end
	end

	local function GetNumDaysToDate(year, month, day)
		local numDays = day;

		for yr = 1, (year -1) do
			if IsLeapYear(yr) then
				numDays = numDays + 366;
			else
				numDays = numDays + 365;
			end
		end

		for m = 1, (month - 1) do
			if m == 2 then
				numDays = numDays + GetFebruaryDays(year);
			else
				numDays = numDays + MonthDays[m];
			end
		end

		return numDays
	end

	local function GetNumSecondsToDate(year, month, day, hour, minute, second)
		hour = hour or 0;
		minute = minute or 0;
		second = second or 0;
		local numDays = GetNumDaysToDate(year, month, day);
		local numSeconds = second;
		numSeconds = numSeconds + numDays * 86400;
		numSeconds = numSeconds + hour * 3600 + minute * 60;
		return numSeconds
	end

	local function ConvertCalendarTime(calendarTime)
		--WoW's CalendarTime See https://warcraft.wiki.gg/wiki/API_C_DateAndTime.GetCurrentCalendarTime
		local year = calendarTime.year;
		local month = calendarTime.month;
		local day = calendarTime.monthDay;
		local hour = calendarTime.hour;
		local minute = calendarTime.minute;
		local second = calendarTime.second or 0;    --the original calendarTime does not contain second

		return {year, month, day, hour, minute, second}
	end

	local function GetCalendarTimeDifference(lhsCalendarTime, rhsCalendarTime)
		--time = {year, month, day, hour, minute, second}
		local time1 = ConvertCalendarTime(lhsCalendarTime);
		local time2 = ConvertCalendarTime(rhsCalendarTime);
		local second1 = GetNumSecondsToDate(unpack(time1));
		local second2 = GetNumSecondsToDate(unpack(time2));
		return second2 - second1
	end
	API.GetCalendarTimeDifference = GetCalendarTimeDifference;


	local function WrapNumberWithBrackets(text)
		text = gsub(text, "%%d%+", "%%d");
		text = gsub(text, "%%d", "%(%%d%+%)");
		return text
	end

	local PATTERN_DAYS = WrapNumberWithBrackets(DAYS_ABBR);
	local PATTERN_HOURS = WrapNumberWithBrackets(HOURS_ABBR);
	local PATTERN_MINUTES = WrapNumberWithBrackets(MINUTES_ABBR);
	local PATTERN_SECONDS = WrapNumberWithBrackets(SECONDS_ABBR);

	local function ConvertTextToSeconds(durationText)
		if not durationText then return 0 end;
		if not match(durationText, "%d") then return 0 end;

		local hours = tonumber(match(durationText, PATTERN_HOURS) or 0);
		local minutes = tonumber(match(durationText, PATTERN_MINUTES) or 0);
		local seconds = tonumber(match(durationText, PATTERN_SECONDS) or 0);

		return 3600 * hours + 60 * minutes + seconds;
	end
	API.TimeLeftTextToSeconds = ConvertTextToSeconds;


	function API.SecondsToDate(seconds)
		local timeString = date("%d %m %y", seconds);
		local day, month, year = strsplit(" ", timeString);
		month = tonumber(month);
		local monthName = CALENDAR_FULLDATE_MONTH_NAMES[month];
		return string.format(L["Format Month Day"], monthName, day);
	end
end

do  -- Item
	local C_Item = C_Item;
	local GetItemSpell = C_Item.GetItemSpell;


	local function ColorizeTextByQuality(text, quality, allowColorBlind)
		if not (text and quality) then
			return text
		end

		local color = API.GetItemQualityColor(quality);
		text = color:WrapTextInColorCode(text);
		if allowColorBlind and GetCVarBool("colorblindMode") then
			text = text.." |cffffffff[".._G[format("ITEM_QUALITY%s_DESC", quality)].."]|r";
		end

		return text
	end
	API.ColorizeTextByQuality = ColorizeTextByQuality;


	local function GetColorizedItemName(itemID)
		local name = C_Item.GetItemNameByID(itemID);
		local quality = C_Item.GetItemQualityByID(itemID);

		return ColorizeTextByQuality(name, quality, true);
	end
	API.GetColorizedItemName = GetColorizedItemName;


	function API.GetItemColor(itemID)
		local quality = C_Item.GetItemQualityByID(itemID) or 1;
		local color = API.GetItemQualityColor(quality);
		if color then
			return color.r, color.g, color.b
		else
			return 1, 1, 1
		end
	end

	local function GetItemSpellID(item)
		local spellName, spellID = GetItemSpell(item);
		return spellID
	end
	API.GetItemSpellID = GetItemSpellID;


	function API.IsToyItem(item)
		return C_ToyBox.GetToyInfo(item) ~= nil
	end


	function API.GetItemSellPrice(item)
		if item then
			local sellPrice = select(11, C_Item.GetItemInfo(item));
			if sellPrice and sellPrice > 0 then
				return sellPrice
			end
		end
	end


	function API.IsMountCollected(mountID)
		local isCollected = select(11, C_MountJournal.GetMountInfoByID(mountID));
		return isCollected
	end


	local InventorySlotName = {
		"HEADSLOT",
		"NECKSLOT",
		"SHOULDERSLOT",
		"SHIRTSLOT",
		"CHESTSLOT",

		"WAISTSLOT",
		"LEGSSLOT",
		"FEETSLOT",
		"WRISTSLOT",
		"HANDSSLOT",

		"FINGER0SLOT_UNIQUE",   --FINGER0SLOT
		"FINGER1SLOT_UNIQUE",   --FINGER1SLOT
		"TRINKET0SLOT_UNIQUE",  --TRINKET0SLOT
		"TRINKET1SLOT_UNIQUE",  --TRINKET1SLOT
		"BACKSLOT",

		"MAINHANDSLOT",
		"SECONDARYHANDSLOT",
		"RANGEDSLOT",
		"TABARDSLOT",
	};

	function API.GetInventorySlotName(slotID)
		local key = InventorySlotName[slotID];
		if key and _G[key] then
			return _G[key]
		else
			return "Slot"..slotID
		end
	end
end

do  -- Tooltip Parser
	local GetInfoByHyperlink = C_TooltipInfo and C_TooltipInfo.GetHyperlink;

	local function GetLineText(lines, index)
		if lines[index] then
			return lines[index].leftText;
		end
	end

	local function GetCreatureName(creatureID, allowSecret)
		if not creatureID then return end;
		local tooltipData = GetInfoByHyperlink("unit:Creature-0-0-0-0-"..creatureID);
		if tooltipData then
			local text = GetLineText(tooltipData.lines, 1);
			if allowSecret then
				return text, not canaccessvalue(text);
			else
				if canaccessvalue(text) then
					return text, false;
				end
			end
		end
	end
	API.GetCreatureName = GetCreatureName;


	function API.LoadCreatureNameWithCallback(creatures, callback, fromRequery)
		local failedCreatures;

		if type(creatures) == "table" then
			local name;
			local n = 0;
			for _, creatureID in ipairs(creatures) do
				name = GetCreatureName(creatureID);
				if name and name ~= "" then
					callback(creatureID, name);
				else
					if not failedCreatures then
						failedCreatures = {};
					end
					n = n + 1;
					failedCreatures[n] = creatureID;
				end
			end
		else
			--when creatures is creatureID (number)
			local name = GetCreatureName(creatures);
			if name and name ~= "" then
				callback(creatures, name);
			else
				failedCreatures = creatures;
			end
		end

		if (not fromRequery) and failedCreatures then
			C_Timer.After(1, function()
				API.LoadCreatureNameWithCallback(failedCreatures, callback, true);
			end);
		end
	end
end

do  -- Fade Frame
	local abs = math.abs;
	local wipe = wipe;

	local fadeInfo = {};
	local fadingFrames = {};

	local f = CreateFrame("Frame");

	local function OnUpdate(self, elpased)
		local i = 1;
		local frame, info, timer, alpha;
		local isComplete = true;
		while fadingFrames[i] do
			frame = fadingFrames[i];
			info = fadeInfo[frame];
			if info then
				timer = info.timer + elpased;
				if timer >= info.duration then
					alpha = info.toAlpha;
					fadeInfo[frame] = nil;
					if info.alterShownState and alpha <= 0 then
						frame:Hide();
					end
				else
					alpha = info.fromAlpha + (info.toAlpha - info.fromAlpha) * timer/info.duration;
					info.timer = timer;
				end
				frame:SetAlpha(alpha);
				isComplete = false;
			end
			i = i + 1;
		end

		if isComplete then
			f:Clear();
		end
	end

	function f:Clear()
		self:SetScript("OnUpdate", nil);
		wipe(fadingFrames);
		wipe(fadeInfo);
	end

	function f:Add(frame, fullDuration, fromAlpha, toAlpha, alterShownState, useConstantDuration)
		local alpha = frame:GetAlpha();
		if alterShownState then
			if toAlpha > 0 then
				frame:Show();
			end
			if toAlpha == 0 then
				if not frame:IsShown() then
					frame:SetAlpha(0);
					alpha = 0;
				end
				if alpha == 0 then
					frame:Hide();
				end
			end
		end
		if fromAlpha == toAlpha or alpha == toAlpha then
			if fadeInfo[frame] then
				fadeInfo[frame] = nil;
			end
			return;
		end
		local duration;
		if useConstantDuration then
			duration = fullDuration;
		else
			if fromAlpha then
				duration = fullDuration * (alpha - toAlpha)/(fromAlpha - toAlpha);
			else
				duration = fullDuration * abs(alpha - toAlpha);
			end
		end
		if duration <= 0 then
			frame:SetAlpha(toAlpha);
			if toAlpha == 0 then
				frame:Hide();
			end
			return;
		end
		fadeInfo[frame] = {
			fromAlpha = alpha,
			toAlpha = toAlpha,
			duration = duration,
			timer = 0,
			alterShownState = alterShownState,
		};
		for i = 1, #fadingFrames do
			if fadingFrames[i] == frame then
				return;
			end
		end
		tinsert(fadingFrames, frame);
		self:SetScript("OnUpdate", OnUpdate);
	end

	function f:SimpleFade(frame, toAlpha, alterShownState, speedMultiplier)
		--Use a constant fading speed: 1.0 in 0.25s
		--alterShownState: if true, run Frame:Hide() when alpha reaches zero / run Frame:Show() at the beginning
		speedMultiplier = speedMultiplier or 1;
		local alpha = frame:GetAlpha();
		local duration = abs(alpha - toAlpha) * 0.25 * speedMultiplier;
		if duration <= 0 then
			return;
		end

		self:Add(frame, duration, alpha, toAlpha, alterShownState, true);
	end

	function f:Snap()
		local i = 1;
		local frame, info;
		while fadingFrames[i] do
			frame = fadingFrames[i];
			info = fadeInfo[frame];
			if info then
				frame:SetAlpha(info.toAlpha);
			end
			i = i + 1;
		end
		self:Clear();
	end

	local function UIFrameFade(frame, duration, toAlpha, initialAlpha)
		if initialAlpha then
			frame:SetAlpha(initialAlpha);
			f:Add(frame, duration, initialAlpha, toAlpha, true, false);
		else
			f:Add(frame, duration, nil, toAlpha, true, false);
		end
	end

	local function UIFrameFadeIn(frame, duration)
		frame:SetAlpha(0);
		f:Add(frame, duration, 0, 1, true, false);
	end


	API.UIFrameFade = UIFrameFade;       --from current alpha
	API.UIFrameFadeIn = UIFrameFadeIn;   --from 0 to 1
end

do  -- Pixel
	local GetPhysicalScreenSize = GetPhysicalScreenSize;

	local function GetPixelForScale(scale, pixelSize)
		local SCREEN_WIDTH, SCREEN_HEIGHT = GetPhysicalScreenSize();
		if pixelSize then
			return pixelSize * (768/SCREEN_HEIGHT)/scale
		else
			return (768/SCREEN_HEIGHT)/scale
		end
	end
	API.GetPixelForScale = GetPixelForScale;

	local function GetPixelForWidget(widget, pixelSize)
		local scale = widget:GetEffectiveScale();
		return GetPixelForScale(scale, pixelSize);
	end
	API.GetPixelForWidget = GetPixelForWidget;

	function API.GetTexturePixelSize(texture)
		local SCREEN_WIDTH, SCREEN_HEIGHT = GetPhysicalScreenSize();
		local scale = texture:GetEffectiveScale();
		local w, h = texture:GetSize();
		local pixel = (768/SCREEN_HEIGHT)/scale;
		return w/pixel, h/pixel
	end

	function API.UpdateTextureSliceScale(textureSlice)
		local SCREEN_WIDTH, SCREEN_HEIGHT = GetPhysicalScreenSize();
		textureSlice:SetScale((768/SCREEN_HEIGHT));
	end
end

do  -- Currency
	local GetCurrencyInfo = C_CurrencyInfo.GetCurrencyInfo;
	local GetCurrencyContainerInfo = C_CurrencyInfo.GetCurrencyContainerInfo or Nop;

	local CurrencyDataProvider = CreateFrame("Frame");
	CurrencyDataProvider.names = {};
	CurrencyDataProvider.icons = {};
	CurrencyDataProvider.qualities = {};
	CurrencyDataProvider.shouldDisplayForUI = {};
	CurrencyDataProvider.PlayerHasMaxWeeklyQuantity = C_CurrencyInfo.PlayerHasMaxWeeklyQuantity;
	CurrencyDataProvider.PlayerHasMaxQuantity = C_CurrencyInfo.PlayerHasMaxQuantity;

	function CurrencyDataProvider:CacheCurrencyInfo(currencyID, info)
		self.names[currencyID] = info.name;
		self.qualities[currencyID] = info.quality;
		self.icons[currencyID] = info.iconFileID;
	end

	function API.GetCurrencyName(currencyID, colorized)
		local name = CurrencyDataProvider.names[currencyID];
		local quality = colorized and CurrencyDataProvider.qualities[currencyID] or 1;

		if not name then
			local info = GetCurrencyInfo(currencyID);
			name = info and info.name;
			if name then
				CurrencyDataProvider:CacheCurrencyInfo(currencyID, info);
			else
				name = "Currency:"..currencyID;
				quality = 1;
			end
		end

		if colorized then
			return API.ColorizeTextByQuality(name, quality)
		else
			return name
		end
	end

	local HiddenDuplicateCurrencies = {
		--No API exposes a currency's CategoryID, so hidden duplicates have to be hardcoded
		--Midnight Season 2
		[3437] = true,	--Adventurer Mistcrest
		[3438] = true,	--Veteran Mistcrest
		[3439] = true,	--Champion Mistcrest
		[3440] = true,	--Hero Mistcrest
		[3441] = true,	--Myth Mistcrest
		[3513] = true,	--Nebulous Voidcore
	};

	function API.GetCurrencyDisplayInfo(currencyID)
		if not currencyID then return end;

		if CurrencyDataProvider.shouldDisplayForUI[currencyID] == nil then
			local info = GetCurrencyInfo(currencyID);
			local name = info and info.name;
			if name then
				if info.iconFileID and info.iconFileID ~= 0 and info.description and info.description ~= "" and (not find(info.description, "(Hidden)")) and (not find(info.description, "DNT")) and (not HiddenDuplicateCurrencies[currencyID]) then
					CurrencyDataProvider.shouldDisplayForUI[currencyID] = true;
					CurrencyDataProvider:CacheCurrencyInfo(currencyID, info);
				else
					CurrencyDataProvider.shouldDisplayForUI[currencyID] = false;
				end
			else
				CurrencyDataProvider.shouldDisplayForUI[currencyID] = false;
			end
		end

		if CurrencyDataProvider.shouldDisplayForUI[currencyID] then
			return CurrencyDataProvider.names[currencyID], CurrencyDataProvider.icons[currencyID], CurrencyDataProvider.qualities[currencyID]
		end
	end

	function API.GetCurrencyEarnedAndCap(currencyID)
		local info = GetCurrencyInfo(currencyID);
		if info then
			if info.useTotalEarnedForMaxQty then
				return info.totalEarned, info.maxQuantity;
			elseif info.maxWeeklyQuantity and info.maxWeeklyQuantity > 0 and info.quantityEarnedThisWeek then
				return info.quantityEarnedThisWeek, info.maxWeeklyQuantity;
			end
		end
	end

	-- This API is false
	-- function API.IsCurrencyUnused(currencyID)
	-- 	local info = GetCurrencyInfo(currencyID);
	-- 	if info and not info.isTypeUnused then
	-- 		return false;
	-- 	else
	-- 		return true;
	-- 	end
	-- end

	function API.ClearUnusedCurrencyCache()
		CurrencyDataProvider.unusedCurrency = nil;
	end

	function API.IsCurrencyUnused(currencyID)
		if not CurrencyDataProvider.unusedCurrency then
			CurrencyDataProvider.unusedCurrency = {};
			local GetCurrencyListInfo = C_CurrencyInfo.GetCurrencyListInfo;

			if GetCurrencyListInfo and C_CurrencyInfo.GetCurrencyListSize then
				local size = C_CurrencyInfo.GetCurrencyListSize();
				if size < 1 then return end;

				local index = size;
				local info = GetCurrencyListInfo(index);
				local dirtyHeaderIndex;

				if info.isHeader and info.name == UNUSED and not info.isHeaderExpanded then
					dirtyHeaderIndex = index;
					C_CurrencyInfo.ExpandCurrencyList(index, true);
				end

				size = C_CurrencyInfo.GetCurrencyListSize();

				for i = size, 1, -1 do
					info = GetCurrencyListInfo(i);
					if info and info.isTypeUnused then
						CurrencyDataProvider.unusedCurrency[info.currencyID] = true;
					else
						break
					end
				end

				if dirtyHeaderIndex then
					C_CurrencyInfo.ExpandCurrencyList(dirtyHeaderIndex, false);
				end
			end
		end

		return CurrencyDataProvider.unusedCurrency[currencyID]
	end

	if CurrencyDataProvider.PlayerHasMaxWeeklyQuantity then
		function API.IsCurrencyFullyEarned(currencyID)
			return CurrencyDataProvider.PlayerHasMaxWeeklyQuantity(currencyID) or CurrencyDataProvider.PlayerHasMaxQuantity(currencyID);
		end
	else
		function API.IsCurrencyFullyEarned(currencyID)
			local earned, max = API.GetCurrencyEarnedAndCap(currencyID);
			if earned and max then
				return earned >= max;
			end
		end
	end


	local IGNORED_OVERFLOW_ID = {
		[3068] = true,      --Delver's Journey
		[3143] = true,      --Delver's Journey
	};

	local function WillCurrencyRewardOverflow(currencyID, rewardQuantity)
		if IGNORED_OVERFLOW_ID[currencyID] then
			return false, 0
		end
		local currencyInfo = GetCurrencyInfo(currencyID);
		local quantity = currencyInfo and (currencyInfo.useTotalEarnedForMaxQty and currencyInfo.totalEarned or currencyInfo.quantity);
		local overflow = quantity and currencyInfo.maxQuantity > 0 and rewardQuantity + quantity > currencyInfo.maxQuantity;
		return overflow, quantity, currencyInfo.useTotalEarnedForMaxQty, currencyInfo.maxQuantity
	end
	API.WillCurrencyRewardOverflow = WillCurrencyRewardOverflow;

	local CoinUtil = {};
	addon.CoinUtil = CoinUtil;

	CoinUtil.patternGold = L["Match Pattern Gold"];
	CoinUtil.patternSilver = L["Match Pattern Silver"];
	CoinUtil.patternCopper = L["Match Pattern Copper"];

	function CoinUtil:GetCopperFromCoinText(coinText)
		local rawCopper = 0;
		local gold = match(coinText, self.patternGold);
		local silver = match(coinText, self.patternSilver);
		local copper = match(coinText, self.patternCopper);

		if gold then
			rawCopper = rawCopper + 10000 * (tonumber(gold) or 0);
		end

		if silver then
			rawCopper = rawCopper + 100 * (tonumber(silver) or 0);
		end

		if copper then
			rawCopper = rawCopper + (tonumber(copper) or 0);
		end

		return rawCopper
	end

	function API.GetCurrencyContainerInfo(currencyID, numItems, name, texture, quality)
		--Used by Merchant UI
		local entry = GetCurrencyContainerInfo(currencyID, numItems);
		if entry then
			return entry.name, entry.icon, entry.displayAmount, entry.quality
		end
		return name, texture, numItems, quality
	end


	CoinUtil.goldTextureFormat = "%s|TInterface\\MoneyFrame\\UI-GoldIcon:%s:%s:2:0|t";
	CoinUtil.silverTextureFormat = "%s|TInterface\\MoneyFrame\\UI-SilverIcon:%s:%s:2:0|t";
	CoinUtil.copperTextureFormat = "%s|TInterface\\MoneyFrame\\UI-CopperIcon:%s:%s:2:0|t";

	function API.GenerateCoinTextureString(amount, height)
		height = height or 14;
		local gold = floor(amount / 10000);
		local silver = floor((amount - (10000 * gold)) / 100);
		local copper = floor((amount - (10000 * gold) - (100 * silver)));

		local BreakUpLargeNumbers = BreakUpLargeNumbers;
		local moneyString;

		if gold > 0 then
			moneyString = CoinUtil.goldTextureFormat:format(BreakUpLargeNumbers(gold), height, height);
		end

		if silver > 0 then
			if moneyString then
				moneyString = moneyString.." "..CoinUtil.silverTextureFormat:format(BreakUpLargeNumbers(silver), height, height);
			else
				moneyString = CoinUtil.silverTextureFormat:format(BreakUpLargeNumbers(silver), height, height);
			end
		end

		if copper > 0 then
			if moneyString then
				moneyString = moneyString.." "..CoinUtil.copperTextureFormat:format(BreakUpLargeNumbers(copper), height, height);
			else
				moneyString = CoinUtil.copperTextureFormat:format(BreakUpLargeNumbers(copper), height, height);
			end
		end

		return moneyString
	end
end

do  -- Chat Message
	--Check if the a rare spawn info has been announced by other players
	local function SearchChatHistory(searchFunc)
		local pool = ChatFrame1 and ChatFrame1.fontStringPool;
		if pool then
			local text, uiMapID, x, y;
			for fontString in pool:EnumerateActive() do
				text = fontString:GetText();
				if text ~= nil then
					if searchFunc(text) then
						return true
					end
				end
			end
		end
		return false
	end
	API.SearchChatHistory = SearchChatHistory;


	function API.HasActiveChatBox()
		local activeWindow = ChatFrameUtil and ChatFrameUtil.GetActiveWindow();
		if activeWindow and activeWindow == GetCurrentKeyBoardFocus() then
			return true
		end
	end

	function API.ChatInsertLink(link)
		if ChatEdit_InsertLink then
			return ChatEdit_InsertLink(link)
		elseif ChatFrameUtil and ChatFrameUtil.InsertLink then
			return ChatFrameUtil.InsertLink(link)
		end
	end

	function API.ChatLinkItem(itemID, itemLink)
		if not itemID then return end;
		if not itemLink then
			itemLink = select(2, C_Item.GetItemInfo(itemID));
		end

		if itemLink then
			return API.ChatInsertLink(itemLink)
		end
	end

	function API.ChatForceLinkItem(itemID, itemLink)
		--This set chat box focus
		if not itemLink then
			itemLink = select(2, C_Item.GetItemInfo(itemID));
		end

		if ChatEdit_LinkItem then
			return ChatEdit_LinkItem(itemID, itemLink)
		elseif ChatFrameUtil and ChatFrameUtil.LinkItem then
			return ChatFrameUtil.LinkItem(itemID, itemLink)
		end
	end
end

do  -- Cursor Position
	local UI_SCALE_RATIO = 1;
	local UIParent = UIParent;
	local EL = CreateFrame("Frame");
	local GetCursorPosition = GetCursorPosition;

	EL:RegisterEvent("UI_SCALE_CHANGED");
	EL:SetScript("OnEvent", function(self, event)
		UI_SCALE_RATIO = 1 / UIParent:GetEffectiveScale();
	end);

	local function GetScaledCursorPosition()
		local x, y = GetCursorPosition();
		return x*UI_SCALE_RATIO, y*UI_SCALE_RATIO
	end
	API.GetScaledCursorPosition = GetScaledCursorPosition;

	function API.GetScaledCursorPositionForFrame(frame)
		local uiScale = frame:GetEffectiveScale();
		local x, y = GetCursorPosition();
		return x / uiScale, y / uiScale;
	end
end

do  -- Game UI
	local function IsInEditMode()
		return EditModeManagerFrame and EditModeManagerFrame:IsEditModeActive();
	end
	API.IsInEditMode = IsInEditMode;
end

do  -- Reputation
	local C_Reputation = C_Reputation;
	local C_MajorFactions = C_MajorFactions;
	local GetFriendshipReputation = C_GossipInfo.GetFriendshipReputation;
	local GetFriendshipReputationRanks = C_GossipInfo.GetFriendshipReputationRanks;
	local GetFactionParagonInfo = C_Reputation.GetFactionParagonInfo or Nop;
	local UnitSex = UnitSex;
	local GetText = GetText;

	local GetFactionDataByID;
	if C_Reputation.GetFactionDataByID then
		GetFactionDataByID = C_Reputation.GetFactionDataByID;
	else    --Classic
		function GetFactionDataByID(factionID)
			local name, description, standingID, barMin, barMax, barValue = GetFactionInfoByID(factionID);
			if name then
				local tbl = {
					name = name,
					factionID = factionID,
					reaction = standingID,
					currentStanding = barValue,
					currentReactionThreshold = barMin,
					nextReactionThreshold = barMax,
				}
				return tbl
			end
		end
	end

	local function GetReputationProgress(factionID)
		if not factionID then return end;

		local level, isFull, currentValue, maxValue, name, reputationType, isUnlocked, reaction;
		local isMajorFaction;
		local repInfo = GetFriendshipReputation(factionID);
		local paragonRepEarned, paragonThreshold, rewardQuestID, hasRewardPending = GetFactionParagonInfo(factionID);

		if repInfo and repInfo.friendshipFactionID and repInfo.friendshipFactionID > 0 then
			reputationType = 2;
			name = repInfo.name;
			reaction = repInfo.reaction;
			isUnlocked = true;
			if repInfo.nextThreshold then
				currentValue = repInfo.standing - repInfo.reactionThreshold;
				maxValue = repInfo.nextThreshold - repInfo.reactionThreshold;
				if maxValue == 0 then
					currentValue = 1;
					maxValue = 1;
				end
			else
				currentValue = 1;
				maxValue = 1;
			end

			local rankInfo = GetFriendshipReputationRanks(repInfo.friendshipFactionID);
			level = rankInfo.currentLevel;
			isFull = level >= rankInfo.maxLevel;
		end

		if C_Reputation.IsMajorFaction and C_Reputation.IsMajorFaction(factionID) then
			local majorFactionData = C_MajorFactions.GetMajorFactionData(factionID);
			if majorFactionData then
				isMajorFaction = true;
				reputationType = 3;
				maxValue = majorFactionData.renownLevelThreshold;
				local isCapped = C_MajorFactions.HasMaximumRenown(factionID);
				currentValue = isCapped and majorFactionData.renownLevelThreshold or majorFactionData.renownReputationEarned or 0;
				level = majorFactionData.renownLevel;
				name = majorFactionData.name;
				isUnlocked = majorFactionData.isUnlocked;
			end
		end

		if not reputationType then
			repInfo = GetFactionDataByID(factionID);
			if repInfo then
				reputationType = 1;
				name = repInfo.name;
				isUnlocked = true;

				if repInfo.currentReactionThreshold then
					currentValue = repInfo.currentStanding - repInfo.currentReactionThreshold;
					maxValue = repInfo.nextReactionThreshold - repInfo.currentReactionThreshold;
					if maxValue == 0 then
						currentValue = 1;
						maxValue = 1;
					end
				else
					currentValue = 1;
					maxValue = 1;
				end

				local zeroLevel = 4;    --Neutral
				reaction = repInfo.reaction;
				level = reaction - zeroLevel;
				isFull = level >= 8; --TEMP DEBUG
			end
		end

		if C_Reputation.IsFactionParagonForCurrentPlayer and C_Reputation.IsFactionParagonForCurrentPlayer(factionID) then
			isFull = true;
			if paragonRepEarned and paragonThreshold and paragonThreshold ~= 0 then
				local paragonLevel = floor(paragonRepEarned / paragonThreshold);
				currentValue = paragonRepEarned - paragonLevel * paragonThreshold;
				maxValue = paragonThreshold;
				level = paragonLevel;
			end
		end

		if reputationType then
			local tbl = {
				level = level,
				currentValue = currentValue,
				maxValue = maxValue,
				isFull = isFull,
				name = name,
				reputationType = reputationType,    --1:Standard, 2:Friendship
				rewardPending = hasRewardPending,
				isUnlocked = isUnlocked,
				reaction = reaction,
			};

			return tbl
		end
	end
	API.GetReputationProgress = GetReputationProgress;


	local function GetParagonValuesAndLevel(factionID)
		local totalEarned, threshold = GetFactionParagonInfo(factionID);
		if totalEarned and threshold and threshold ~= 0 then
			local paragonLevel = floor(totalEarned / threshold);    --How many times the player has reached paragon
			local currentValue = totalEarned - paragonLevel * threshold;
			return currentValue, threshold, paragonLevel
		end

		if C_Reputation.IsFactionParagon and C_Reputation.IsFactionParagon(factionID) then
			return 0, 1, 0;
		else
			return 1, 1, 0;
		end
	end
	API.GetParagonValuesAndLevel = GetParagonValuesAndLevel;


	local function GetReputationStandingText(reaction)
		if type(reaction) == "string" then
			--Friendship
			return reaction
		end
		local gender = UnitSex("player");
		local reputationStandingtext = GetText("FACTION_STANDING_LABEL"..reaction, gender);    --GetText: Game API that returns localized texts
		return reputationStandingtext
	end
	API.GetReputationStandingText = GetReputationStandingText;


	local function GetFactionStatusText(factionID, simplified, showFactionName)
		--Derived from Blizzard ReputationFrame_InitReputationRow in ReputationFrame.lua
		if not factionID then return end;
		local factionName;
		local p1, description, standingID, barMin, barMax, barValue = GetFactionDataByID(factionID);

		if type(p1) == "table" then
			standingID = p1.reaction;
			barMin = p1.currentReactionThreshold;
			barMax = p1.nextReactionThreshold;
			barValue = p1.currentStanding;
			factionName = p1.name;
		else
			factionName = p1;
		end

		local isParagon = C_Reputation.IsFactionParagon and C_Reputation.IsFactionParagon(factionID);
		local isMajorFaction = C_Reputation.IsMajorFaction and C_Reputation.IsMajorFaction(factionID);
		local repInfo = GetFriendshipReputation(factionID);

		local isCapped;
		local factionStandingtext;  --Revered/Junior/Renown 1
		local cappedAlert;
		local isFriendship;

		if repInfo and repInfo.friendshipFactionID > 0 then --Friendship
			isFriendship = true;
			factionStandingtext = repInfo.reaction;

			if repInfo.nextThreshold then
				barMin, barMax, barValue = repInfo.reactionThreshold, repInfo.nextThreshold, repInfo.standing;
			else
				barMin, barMax, barValue = 0, 1, 1;
				isCapped = true;
			end

			local rankInfo = GetFriendshipReputationRanks(repInfo.friendshipFactionID);
			if rankInfo then
				factionStandingtext = factionStandingtext .. format(" (Lv. %s/%s)", rankInfo.currentLevel, rankInfo.maxLevel);
			end

		elseif isMajorFaction then
			local majorFactionData = C_MajorFactions.GetMajorFactionData(factionID);
			if majorFactionData then
				barMin, barMax = 0, majorFactionData.renownLevelThreshold;
				isCapped = C_MajorFactions.HasMaximumRenown(factionID);
				barValue = isCapped and majorFactionData.renownLevelThreshold or majorFactionData.renownReputationEarned or 0;
				factionStandingtext = L["Renown Level Label"] .. majorFactionData.renownLevel;
			end
		elseif (standingID and standingID > 0) then
			isCapped = standingID == 8;  --MAX_REPUTATION_REACTION
			factionStandingtext = GetReputationStandingText(standingID);
		end

		if isParagon and isCapped then
			local totalEarned, threshold, rewardQuestID, hasRewardPending = GetFactionParagonInfo(factionID);
			if totalEarned and threshold and threshold ~= 0 then
				local paragonLevel = floor(totalEarned / threshold);
				local currentValue = totalEarned - paragonLevel * threshold;
				--factionStandingtext = ("|cff00ccff"..L["Paragon Reputation"].."|r %d/%d"):format(currentValue, threshold);
				factionStandingtext = "|cff00ccff"..L["Paragon Reputation"].."|r";
				barMin = 0;
				barValue = currentValue;
				barMax = threshold;
			end

			if hasRewardPending then
				cappedAlert = "|cffff4800"..L["Unclaimed Reward Alert"].."|r";
			end
		else
			if isCapped and factionStandingtext then
				factionStandingtext = factionStandingtext.." "..L["Level Maxed"];
			end
		end

		local rolloverText; --(0/24000)
		if barMin and barValue and barMax and (isParagon or (not isCapped)) then
			rolloverText = format("(%s/%s)", barValue - barMin, barMax - barMin);
			if simplified then
				factionStandingtext = isFriendship and repInfo.reaction or factionStandingtext or "";
				local text = factionStandingtext.." "..rolloverText
				if cappedAlert then
					text = text.."\n"..cappedAlert;
				end
				return text, factionName
			end
		end

		local text;

		if factionStandingtext then
			if showFactionName and not text then text = factionName.." "; end;
			if not text then text = L["Current Colon"] end;
			factionStandingtext = " |cffffffff"..factionStandingtext.."|r";
			text = text .. factionStandingtext;
		end

		if rolloverText then
			if showFactionName and not text then text = factionName.." "; end;
			if not text then text = L["Current Colon"] end;
			rolloverText = "  |cffffffff"..rolloverText.."|r";
			text = text .. rolloverText;
		end

		if text then
			if not showFactionName then
				text = " \n"..text;
			end

			if cappedAlert then
				text = text.."\n"..cappedAlert;
			end
		end

		return text, factionName
	end
	API.GetFactionStatusText = GetFactionStatusText;


	local function GetReputationChangeFromText(text)
		local name, amount;
		name, amount = match(text, L["Match Pattern Rep 1"]);
		if not name then
			name, amount = match(text, L["Match Pattern Rep 2"]);
		end
		if name then
			if amount then
				amount = gsub(amount, ",", "");
				amount = tonumber(amount);
			end
			return name, amount
		end
	end
	API.GetReputationChangeFromText = GetReputationChangeFromText;


	function API.GetMaxRenownLevel(factionID)
		local renownLevelsInfo = C_MajorFactions.GetRenownLevels(factionID);
		if renownLevelsInfo then
			return renownLevelsInfo[#renownLevelsInfo].level
		end
	end

	function API.GetPlayerFactionIndex()
		local englishFaction = UnitFactionGroup("player");
		if englishFaction == "Horde" then
			return 2
		else
			return 1
		end
	end
end

do  -- System
	local GetMouseFoci = GetMouseFoci;

	local function GetMouseFocus()
		local objects = GetMouseFoci();
		return objects and objects[1]
	end
	API.GetMouseFocus = GetMouseFocus;


	local WorldFrame = WorldFrame;
	function API.IsWorldFrameFocused()
		--Some addons may create a frame with propagateMouseInput over the WorldFrame
		local obj = GetMouseFocus();
		return obj == nil or obj == WorldFrame or (obj:CanPropagateMouseMotion() or obj:CanPropagateMouseClicks())
	end


	local ModifierKeyName = {
		LSHIFT = "Shift",
		LCTRL = "Ctrl",
		LALT = "Alt",
	};

	if IsMacClient and IsMacClient() then
		--Mac OS
		ModifierKeyName.LCTRL = "Command";
		ModifierKeyName.LALT = "Option";
	end

	ModifierKeyName.RSHIFT = ModifierKeyName.LSHIFT;
	ModifierKeyName.RCTRL = ModifierKeyName.LCTRL;
	ModifierKeyName.RALT = ModifierKeyName.LALT;

	function API.GetModifierKeyName(key)
		if key and ModifierKeyName[key] then
			return ModifierKeyName[key]
		end
	end


	function API.HandleModifiedItemClick(link, itemLocation)
		if InCombatLockdown() then return false end;

		if IsModifiedClick("CHATLINK") then
			if API.ChatInsertLink(link) then
				return true
			end
		end

		if IsModifiedClick("DRESSUP") then
			if itemLocation then
				return DressUpItemLocation(itemLocation)
			end
			return DressUpLink(link)
		end
	end


	function API.ToggleBlizzardTokenUIIfWarbandCurrency(currencyID)
		if InCombatLockdown() then return end;

		local info = currencyID and C_CurrencyInfo.GetCurrencyInfo(currencyID);
		if not (info and info.isAccountTransferable) then return end;

		local onlyShow = false;      --If true, don't hide the frame when shown
		ToggleCharacter("TokenFrame", onlyShow);
	end


	function API.AddButtonToAddonCompartment(identifier, name, icon, onClickFunc, onEnterFunc, onLeaveFunc)
		local f = AddonCompartmentFrame;
		if not f then return end;

		for index, addonData in ipairs(f.registeredAddons) do
			if addonData.identifier == identifier then
				return
			end
		end

		local addonData = {
			identifier = identifier,
			text = name,
			icon = icon,
			func = onClickFunc,
			funcOnEnter = onEnterFunc,
			funcOnLeave = onLeaveFunc,
		};

		f:RegisterAddon(addonData)
	end


	function API.RemoveButtonFromAddonCompartment(identifier)
		local f = AddonCompartmentFrame;
		if not f then return end;

		for index, addonData in ipairs(f.registeredAddons) do
			if addonData.identifier == identifier then
				table.remove(f.registeredAddons, index);
				f:UpdateDisplay();
				return
			end
		end
	end


	function API.TriggerExpansionMinimapButtonAlert(text) -- unused
		if ExpansionLandingPageMinimapButton then
			ExpansionLandingPageMinimapButton:TriggerAlert(text);
		end
	end

	function API.CloseBossBanner()
		local banner = BossBanner;
		if not banner then return end;

		banner:StopAnimating();
		banner:Hide();
		banner.lootShown = 0;
		banner.pendingLoot = {};

		if banner.baseHeight then
			banner:SetHeight(banner.baseHeight);
		end

		if banner.LootFrames then
			for _, f in ipairs(banner.LootFrames) do
				f:Hide();
			end
		end

		local textureKeys = {
			"BannerTop", "BannerBottom", "BannerMiddle", "BottomFillagree", "SkullSpikes", "RightFillagree", "LeftFillagree",
			"Title", "SubTitle", "FlashBurst", "FlashBurstLeft", "FlashBurstCenter", "RedFlash",
		};

		for _, key in ipairs(textureKeys) do
			if banner[key] then
				banner[key]:SetAlpha(0);
			end
		end

		TopBannerManager_BannerFinished();
	end

	function API.AddFrameToUISpecialFrames(frame, state)
		local frameName = frame:GetName();
		if not frameName then return end;

		if state then
			for i, name in ipairs(UISpecialFrames) do
				if name == frameName then
					return
				end
			end
			table.insert(UISpecialFrames, frameName);
		else
			for i, name in ipairs(UISpecialFrames) do
				if name == frameName then
					table.remove(UISpecialFrames, i);
					return
				end
			end
		end
	end
end

do  -- Player
	local function GetPlayerMaxLevel()
		local serverExpansionLevel = GetServerExpansionLevel();
		local maxLevel = GetMaxLevelForExpansionLevel(serverExpansionLevel);
		return maxLevel or 80
	end
	API.GetPlayerMaxLevel = GetPlayerMaxLevel;


	local function IsPlayerAtMaxLevel()
		local maxLevel = GetPlayerMaxLevel();
		local playerLevel = UnitLevel("player");
		return playerLevel >= maxLevel
	end
	API.IsPlayerAtMaxLevel = IsPlayerAtMaxLevel;


	function API.IsGreatVaultFeatureAvailable()
		return IsPlayerAtMaxLevel() and C_WeeklyRewards ~= nil;
	end

	function API.IsPlayerClass(classFilename)
		local _, name = UnitClass("player");
		return name == classFilename;
	end
end

do  -- ObjectPool
	local ObjectPoolMixin = {};

	function ObjectPoolMixin:RemoveObject(obj)
		obj:Hide();
		obj:ClearAllPoints();

		if obj.OnRemoved then
			obj:OnRemoved();
		end

		if self.onRemovedFunc then
			self.onRemovedFunc(obj);
		end
	end

	function ObjectPoolMixin:RecycleObject(obj)
		local isActive;

		for i, activeObject in ipairs(self.activeObjects) do
			if activeObject == obj then
				tremove(self.activeObjects, i);
				isActive = true;
				break
			end
		end

		if isActive then
			self:RemoveObject(obj);
			self.numUnused = self.numUnused + 1;
			self.unusedObjects[self.numUnused] = obj;
		end
	end

	function ObjectPoolMixin:CreateObject()
		local obj = self.createObjectFunc();
		tinsert(self.objects, obj);
		obj.Release = self.Object_Release;
		return obj
	end

	function ObjectPoolMixin:Acquire()
		local obj;

		if self.numUnused > 0 then
			obj = tremove(self.unusedObjects, self.numUnused);
			self.numUnused = self.numUnused - 1;
		end

		if not obj then
			obj = self:CreateObject();
		end

		tinsert(self.activeObjects, obj);
		obj:Show();

		if self.onAcquiredFunc then
			self.onAcquiredFunc(obj);
		end

		return obj
	end

	function ObjectPoolMixin:ReleaseAll()
		if #self.activeObjects == 0 then return end;

		for _, obj in ipairs(self.activeObjects) do
			self:RemoveObject(obj);
		end

		self.activeObjects = {};
		self.unusedObjects = {};

		for index, obj in ipairs(self.objects) do
			self.unusedObjects[index] = obj;
		end

		self.numUnused = #self.objects;
	end
	ObjectPoolMixin.Release = ObjectPoolMixin.ReleaseAll;

	function ObjectPoolMixin:GetTotalObjects()
		return #self.objects
	end

	function ObjectPoolMixin:CallAllObjects(method, ...)
		for i, obj in ipairs(self.objects) do
			obj[method](obj, ...);
		end
	end

	function ObjectPoolMixin:Object_Release()
		--Override
	end

	function ObjectPoolMixin:GetActiveObjects()
		return self.activeObjects
	end

	function ObjectPoolMixin:EnumerateActive()
		return ipairs(self.activeObjects)
	end

	function ObjectPoolMixin:DebugPrint()
		print(#self.objects, self.numUnused, #self.activeObjects)
	end

	local function CreateObjectPool(createObjectFunc, onRemovedFunc, onAcquiredFunc)
		local pool = {};
		API.Mixin(pool, ObjectPoolMixin);

		local function Object_Release(f)
			pool:RecycleObject(f);
		end
		pool.Object_Release = Object_Release;

		pool.objects = {};
		pool.activeObjects = {};
		pool.unusedObjects = {};
		pool.numUnused = 0;
		pool.createObjectFunc = createObjectFunc;
		pool.onRemovedFunc = onRemovedFunc;
		pool.onAcquiredFunc = onAcquiredFunc;

		return pool
	end
	API.CreateObjectPool = CreateObjectPool;
end

do  -- Transmog
	if addon.IS_MODERN or addon.IsToCVersionEqualOrNewerThan(40000) then
		local GetSourceInfo = C_TransmogCollection.GetSourceInfo;
		local GetAllAppearanceSources = C_TransmogCollection.GetAllAppearanceSources;
		local GetItemInfo = C_TransmogCollection.GetItemInfo;
		local PlayerKnowsSource = C_TransmogCollection.PlayerHasTransmogItemModifiedAppearance;


		function API.IsUncollectedTransmogByItemInfo(itemInfo)
			--C_TransmogCollection.PlayerHasTransmogByItemInfo isn't reliable
			local visualID, sourceID = GetItemInfo(itemInfo);
			if sourceID and sourceID ~= 0 and (not PlayerKnowsSource(sourceID)) then
				return true
			end
		end


		function API.IsAppearanceCollected(appearanceID)
			local sources = GetAllAppearanceSources(appearanceID);
			if sources then
				for _, itemModifiedAppearanceID in ipairs(sources) do
					local sourceInfo = GetSourceInfo(itemModifiedAppearanceID);
					if sourceInfo and sourceInfo.isCollected then
						return true
					end
				end
			end
			return false
		end

		function API.GetNumCollectedAppearanceSources(appearanceID)
			local sources = GetAllAppearanceSources(appearanceID);
			local numCollected = 0;
			local numTotal = 0;
			if sources then
				for _, itemModifiedAppearanceID in ipairs(sources) do
					local sourceInfo = GetSourceInfo(itemModifiedAppearanceID);
					if sourceInfo then
						if sourceInfo.isCollected then
							numCollected = numCollected + 1;
						end
						numTotal = numTotal;
					end
				end
			end
			return numCollected, numTotal
		end
	else
		API.IsUncollectedTransmogByItemInfo = Nop;
		API.IsAppearanceCollected = Nop;
	end
end

do  -- Tooltip
	if C_TooltipInfo then
		addon.TooltipAPI = C_TooltipInfo;
	else
		--For Classic where C_TooltipInfo doesn't exist:

		local TooltipAPI = {};
		local CreateColor = CreateColor;
		local TOOLTIP_NAME = "Redux_LootClassicVirtualTooltip";
		local TP = CreateFrame("GameTooltip", TOOLTIP_NAME, nil, "GameTooltipTemplate");
		local UIParent = UIParent;

		TP:SetOwner(UIParent, 'ANCHOR_NONE');
		TP:SetClampedToScreen(false);
		TP:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 0, -128);
		TP:Show();
		TP:SetScript("OnUpdate", nil);


		local UpdateFrame = CreateFrame("Frame");

		local function UpdateTooltipInfo_OnUpdate(self, elapsed)
			self.t = self.t + elapsed;
			if self.t > 0.2 then
				self.t = 0;
				self:SetScript("OnUpdate", nil);
				addon.CallbackRegistry:Trigger("SharedTooltip.TOOLTIP_DATA_UPDATE", 0);
			end
		end

		function UpdateFrame:OnItemChanged(numLines)
			self.t = 0;
			self.numLines = numLines;
			self:SetScript("OnUpdate", UpdateTooltipInfo_OnUpdate);
		end

		local function GetTooltipHyperlink()
			local name, link = TP:GetItem();
			if link then
				return link
			end

			name, link = TP:GetSpell();
			if link then
				return "spell:"..link
			end
		end

		local function GetTooltipTexts()
			local numLines = TP:NumLines();
			if numLines == 0 then return end;

			local tooltipData = {};
			tooltipData.dataInstanceID = 0;

			local addItemLevel;
			local itemLink = GetTooltipHyperlink();

			if itemLink then
				if itemLink ~= TP.hyperlink then
					UpdateFrame:OnItemChanged(numLines);
				end

				if C_Item.IsEquippableItem(itemLink) then
					addItemLevel = C_Item.GetDetailedItemLevelInfo(itemLink);
				end
			end

			TP.hyperlink = itemLink;
			tooltipData.hyperlink = itemLink;

			local lines = {};
			local n = 0;

			local fs, text;
			for i = 1, numLines do
				if i == 2 and addItemLevel then
					n = n + 1;
					lines[n] = {
						leftText = L["Format Item Level"]:format(addItemLevel);
						leftColor = CreateColor(1, 0.82, 0),
					};
				end

				fs = _G[TOOLTIP_NAME.."TextLeft"..i];
				if fs then
					n = n + 1;

					local r, g, b = fs:GetTextColor();
					text = fs:GetText();
					local lineData = {
						leftText = text,
						leftColor = CreateColor(r, g, b),
						rightText = nil,
						wrapText = true,
						leftOffset = 0,
					};

					fs = _G[TOOLTIP_NAME.."TextRight"..i];
					if fs then
						text = fs:GetText();
						if text and text ~= "" then
							r, g, b = fs:GetTextColor();
							lineData.rightText = text;
							lineData.rightColor = CreateColor(r, g, b);
						end
					end

					lines[n] = lineData;
				end
			end

			local sellPrice = API.GetItemSellPrice(itemLink);
			if sellPrice then
				n = n + 1;
				lines[n] = {
					leftText = "",  --this will be ignored by our tooltip
					price = sellPrice,
				};
			end

			tooltipData.lines = lines;
			return tooltipData
		end

		do
			local accessors = {
				SetItemByID = "GetItemByID",
				SetCurrencyByID = "GetCurrencyByID",
				SetQuestItem = "GetQuestItem",
				SetQuestCurrency = "GetQuestCurrency",
				SetSpellByID = "GetSpellByID",
				SetItemByGUID = "GetItemByGUID",
				SetHyperlink = "GetHyperlink",
				SetMerchantItem = "GetMerchantItem",
			};

			for accessor, getterName in pairs(accessors) do
				if TP[accessor] then
					local function GetterFunc(...)
						TP:ClearLines();
						TP:SetOwner(UIParent, "ANCHOR_PRESERVE");
						TP[accessor](TP, ...);
						return GetTooltipTexts();
					end

					TooltipAPI[getterName] = GetterFunc;
				end
			end
		end

		addon.TooltipAPI = TooltipAPI;
	end


	local function SetTooltipWithPostCall(tooltip, tooltipPostCall, getterName, ...)
		local tooltipInfo = {
			getterName = getterName,
			getterArgs = { ... };
		};
		tooltipInfo.tooltipPostCall = tooltipPostCall;
		tooltip:ProcessInfo(tooltipInfo);
	end
	API.SetTooltipWithPostCall = SetTooltipWithPostCall;


	function API.GetDescriptionFromTooltip(questID)
		if questID then
			local hyperlink = "|Hquest:"..questID.."|h";
			local data = addon.TooltipAPI.GetHyperlink(hyperlink);
			if data then    --line3 is for unaccepeted quest
				local index;
				if C_QuestLog.IsOnQuest(questID) then
					index = 4;
				else
					index = 3;
				end
				return data.lines[index] and data.lines[index].leftText or nil
			end
		end
	end


	local PseudoTooltipInfoMixin = {};
	do
		function PseudoTooltipInfoMixin:AddBlankLine()
			tinsert(self.tooltipData.lines, {
				leftText = " ",
				wrapText = true,
			});
		end

		function PseudoTooltipInfoMixin:AddLine(text, r, g, b, wrapText)
			local color;
			if type(r) == "table" then
				color = r;
			else
				color = CreateColor(r, g, b);
			end
			if wrapText == nil then
				wrapText = true;
			end

			tinsert(self.tooltipData.lines, {
				leftText = text,
				leftColor = color,
				wrapText = wrapText,
			});
		end

		function PseudoTooltipInfoMixin:AddDoubleLine(leftText, rightText, leftR, leftG, leftB, rightR, rightG, rightB)
			local leftColor, rightColor;
			if type(leftR) == "table" then
				leftColor = leftR;
				rightColor = leftG;
			else
				leftColor = CreateColor(leftR, leftG, leftB);
				rightColor = CreateColor(rightR, rightG, rightB);
			end
			tinsert(self.tooltipData.lines, {
				leftText = leftText,
				leftColor = leftColor,
				rightText = rightText,
				rightColor = rightColor,
			});
		end
	end

	function API.CreateAppendTooltipInfo()
		local info = {};
		info.append = true;
		info.tooltipData = {};
		info.tooltipData.lines = {};
		API.Mixin(info, PseudoTooltipInfoMixin);
		info:AddBlankLine();
		return info
	end

	function API.DisplayTooltipInfoOnTooltip(tooltip, info)
		if tooltip.ProcessInfo and tooltip:IsShown() then
			tooltip:ProcessInfo(info);
			tooltip:Show();
		end
	end

	function API.ConvertTooltipInfoToOneString(text, getterName, ...)
		-- where ... are getterArgs
		-- Ignore textures

		local data = C_TooltipInfo[getterName](...)
		if data and data.lines then
			local lineText;
			for i, line in ipairs(data.lines) do
				--print(i, line.type, line.leftText);
				lineText = line.leftText;
				if i == 1 and lineText == "" then
					lineText = nil;
				end
				if lineText then
					if line.leftColor then
						lineText = line.leftColor:WrapTextInColorCode(lineText);
					end
					if text then
						text = text.."\n"..lineText;
					else
						text = lineText;
					end
				end
				lineText = line.rightText;
				if lineText and lineText ~= "" then
					if line.rightColor then
						lineText = line.rightColor:WrapTextInColorCode(lineText);
					end
					if text then
						text = text.."\n"..lineText;
					else
						text = lineText;
					end
				end
			end
		end
		return text
	end


	local TextureInfoTable = {
		width = 14,
		height = 14,
		margin = { left = 0, right = 4, top = 0, bottom = 0 },
		texCoords = { left = 0.0625, right = 0.9375, top = 0.0625, bottom = 0.9375 },
	};

	function API.AddTextureToTooltip(tooltip, texture)
		tooltip:AddTexture(texture, TextureInfoTable);
	end

	function API.AddCraftingReagentToTooltip(tooltip, item, quantityRequired)
		local name = C_Item.GetItemNameByID(item) or ("item:"..item);
		local count = C_Item.GetItemCount(item, true, false, true, true);
		local icon =  C_Item.GetItemIconByID(item);
		local rightText;
		local isRed;

		if quantityRequired then
			rightText = count.."/"..quantityRequired;
			isRed = count < quantityRequired;
		else
			rightText = count;
		end

		if isRed then
			tooltip:AddDoubleLine(name, rightText, 1, 0.125, 0.125, 1, 0.125, 0.125);
		else
			tooltip:AddDoubleLine(name, rightText, 1, 1, 1, 1, 1, 1);
		end

		tooltip:AddTexture(icon, TextureInfoTable);

		return true
	end

	function API.AddCurrencyToTooltip(tooltip, currencyID)
		local info = C_CurrencyInfo.GetCurrencyInfo(currencyID);
		if info then
			local a;
			if info.quantity > 0 then
				a = 1;
			else
				a = 0.5;
			end
			tooltip:AddDoubleLine(info.name, string.format("%s|T%s:0:0|t", BreakUpLargeNumbers(info.quantity), info.iconFileID), a, a, a, a, a, a);
		end
	end


	local AdditionalTooltip = {};

	function API.SetExtraTooltipForCurrency(currencyID, line)
		--line: string or function
		AdditionalTooltip[currencyID] = line;
	end

	function API.GetExtraTooltipForCurrency(currencyID)
		local text = AdditionalTooltip[currencyID];
		if type(text) == "function" then
			text = text();
		end
		return text
	end
end

do  -- AsyncCallback
	local AsyncCallback = CreateFrame("Frame");

	--LoadQuestAPI is not available in 60 Classic
	--In this case we will run all callbacks when the time is up
	AsyncCallback.WoWAPI_LoadQuest = C_QuestLog.RequestLoadQuestByID;
	AsyncCallback.WoWAPI_LoadItem = C_Item.RequestLoadItemDataByID;
	AsyncCallback.WoWAPI_LoadSpell = C_Spell.RequestLoadSpellData;

	local CreatureNameCache = {};

	function AsyncCallback:RunAllCallbacks(list)
		for id, callbacks in pairs(list) do
			for _, callbackInfo in ipairs(callbacks) do
				if (callbackInfo.oneTime and not callbackInfo.processed) or (callbackInfo.oneTime == false) then
					callbackInfo.processed = true;
					callbackInfo.func(id);
				end
			end
		end
	end

	function AsyncCallback:OnEvent(event, ...)
		local id, success = ...
		local list;

		if event == "QUEST_DATA_LOAD_RESULT" then
			list = self.questCallbacks;
		elseif event == "ITEM_DATA_LOAD_RESULT" then
			list = self.itemCallbacks;
		elseif event == "SPELL_DATA_LOAD_RESULT" then
			list = self.spellCallbacks;
		end

		if list and id and success then
			if list[id] then
				for _, callbackInfo in ipairs(list[id]) do
					if (callbackInfo.oneTime and not callbackInfo.processed) or (callbackInfo.oneTime == false) then
						callbackInfo.processed = true;
						callbackInfo.func(id);
					end
				end
			end
		end

		self.t = 0;
	end
	AsyncCallback:SetScript("OnEvent", AsyncCallback.OnEvent);

	function AsyncCallback:OnUpdate(elapsed)
		self.t = self.t + elapsed;
		if self.t > 0.5 then
			self.t = nil;
			self:SetScript("OnUpdate", nil);

			if self.questCallbacks then
				if self.LoadQuest then
					self:UnregisterEvent("QUEST_DATA_LOAD_RESULT");
				end
				if self.runCallbackAfter then
					self:RunAllCallbacks(self.questCallbacks);
				end
				self.questCallbacks = nil;
			end

			if self.itemCallbacks then
				if self.LoadItem then
					self:UnregisterEvent("ITEM_DATA_LOAD_RESULT");
				end
				self:RunAllCallbacks(self.itemCallbacks);
				self.itemCallbacks = nil;
			end

			if self.spellCallbacks then
				if self.LoadSpell then
					self:UnregisterEvent("SPELL_DATA_LOAD_RESULT");
				end
				self:RunAllCallbacks(self.spellCallbacks);
				self.spellCallbacks = nil;
			end

			if self.creatureCallbacks then
				for id, callbacks in pairs(self.creatureCallbacks) do
					local name = API.GetCreatureName(id);
					if name and name ~= "" then
						CreatureNameCache[id] = name;
					else
						name = nil;
					end
					if name then
						for _, callbackInfo in ipairs(callbacks) do
							if not callbackInfo.processed then
								callbackInfo.processed = true;
								callbackInfo.func(id, name);
							end
						end
					end
				end
				self.creatureCallbacks = nil;
			end
		end
	end

	function AsyncCallback:AddCallback(key, id, callback, oneTime)
		if not self[key] then
			self[key] = {};
		end

		if not self[key][id] then
			self[key][id] = {};
		end

		if oneTime == nil then
			oneTime = true;
		end

		local callbackInfo = {
			func = callback,
			oneTime = oneTime,
			processed = false,
		};

		tinsert(self[key][id], callbackInfo);
	end


	function CallbackRegistry:LoadQuest(id, callback, oneTime)
		AsyncCallback:AddCallback("questCallbacks", id, callback, oneTime);
		if AsyncCallback.WoWAPI_LoadQuest then
			AsyncCallback:RegisterEvent("QUEST_DATA_LOAD_RESULT");
			AsyncCallback.WoWAPI_LoadQuest(id);
		else
			AsyncCallback.runCallbackAfter = true;
		end
		AsyncCallback.t = 0;
		AsyncCallback:SetScript("OnUpdate", AsyncCallback.OnUpdate);
	end

	function CallbackRegistry:LoadItem(id, callback, oneTime)
		AsyncCallback:AddCallback("itemCallbacks", id, callback, oneTime);
		if AsyncCallback.WoWAPI_LoadItem then
			AsyncCallback:RegisterEvent("ITEM_DATA_LOAD_RESULT");
			AsyncCallback.WoWAPI_LoadItem(id);
		else
			AsyncCallback.runCallbackAfter = true;
		end
		AsyncCallback.t = 0;
		AsyncCallback:SetScript("OnUpdate", AsyncCallback.OnUpdate);
	end

	function CallbackRegistry:LoadSpell(id, callback, oneTime)
		AsyncCallback:AddCallback("spellCallbacks", id, callback, oneTime);
		if AsyncCallback.WoWAPI_LoadSpell then
			AsyncCallback:RegisterEvent("SPELL_DATA_LOAD_RESULT");
			AsyncCallback.WoWAPI_LoadSpell(id);
		else
			AsyncCallback.runCallbackAfter = true;
		end
		AsyncCallback.t = 0;
		AsyncCallback:SetScript("OnUpdate", AsyncCallback.OnUpdate);
	end

	function CallbackRegistry:LoadCreature(id, callback)
		--Usually used to get npc name
		AsyncCallback:AddCallback("creatureCallbacks", id, callback);
		AsyncCallback.t = 0;
		AsyncCallback:SetScript("OnUpdate", AsyncCallback.OnUpdate);
	end


	function API.GetAndCacheCreatureName(creatureID, allowSecret)
		if CreatureNameCache[creatureID] then
			return CreatureNameCache[creatureID]
		end
		local name, isSecret = API.GetCreatureName(creatureID, allowSecret);
		if (not isSecret) and name and name ~= "" then
			CreatureNameCache[creatureID] = name;
		else
			name = nil;
		end
		return name
	end
end

do  -- Container Item Processor
	local GetItemCount = C_Item.GetItemCount;
	local GetContainerNumSlots = C_Container.GetContainerNumSlots;
	local GetContainerItemID = C_Container.GetContainerItemID;
	local GetItemInfoInstant = C_Item.GetItemInfoInstant;
	local GetBagItem = C_TooltipInfo and C_TooltipInfo.GetBagItem;

	local function GetItemBagPosition(itemID)
		local count = GetItemCount(itemID); --unused arg2: Include banks
		if count and count > 0 then
			for bagID = 0, 4 do
				for slotID = 1, GetContainerNumSlots(bagID) do
					if(GetContainerItemID(bagID, slotID) == itemID) then
						return bagID, slotID
					end
				end
			end
		end
	end
	API.GetItemBagPosition = GetItemBagPosition;

	---@param predicate function predicate(itemID) return boolean
	---@param maxMatches number? Stop once finding enough items
	---@return table? itemIDs A list of itemID. Sorted.
	function API.GetBagItemIDsByPredicate(predicate, maxMatches)
		local items = {};
		local numMatches = 0;
		local itemID;
		local continue = true;
		for bagID = 0, 4 do
			for slotID = 1, GetContainerNumSlots(bagID) do
				itemID = GetContainerItemID(bagID, slotID);
				if itemID and predicate(itemID) then
					if not items[itemID] then
						items[itemID] = true;
						numMatches = numMatches + 1;
						if maxMatches and numMatches >= maxMatches then
							continue = false;
							break;
						end
					end
				end
			end
			if not continue then
				break;
			end
		end
		if numMatches > 0 then
			local list = {};
			local n = 0;
			for id in pairs(items) do
				n = n + 1;
				list[n] = id;
			end
			table.sort(list);
			return list;
		end
	end

	local Processor = CreateFrame("Frame");
	local ITEM_OPENABLE = ITEM_OPENABLE or "<Right Click to Open>";
	local OPENABLE_ITEM = {};

	function Processor:OnUpdate_Queue(elapsed)
		self.t = self.t + elapsed;
		if self.t > 0.1 then
			self.t = 0;
			self:SetScript("OnUpdate", nil);
			local itemID;
			local anyMatch;

			for bagID = 0, 4 do
				for slotID = 1, GetContainerNumSlots(bagID) do
					itemID = GetContainerItemID(bagID, slotID);
					if self.queue[itemID] ~= nil then
						if self.queue[itemID].bagPosition == nil then
							anyMatch = true;
							self.queue[itemID].bagPosition = {bagID, slotID};
							if OPENABLE_ITEM[itemID] == nil then
								GetBagItem(bagID, slotID);
							end
						end
					end
				end
			end

			if anyMatch then
				self:SetScript("OnUpdate", self.OnUpdate_Tooltip);
			end
		end
	end

	function Processor:OnUpdate_Tooltip(elapsed)
		self.t = self.t + elapsed;
		if self.t > 0.1 then
			self.t = 0;
			self:SetScript("OnUpdate", nil);
			local tooltipData;
			local lines;
			local leftText;
			local openable;
			local bag, slot;
			for itemID, v in pairs(self.queue) do
				if v.bagPosition then
					bag = v.bagPosition[1];
					slot = v.bagPosition[2];
					tooltipData = GetBagItem(bag, slot);

					if OPENABLE_ITEM[itemID] then
						openable = true;
					else
						openable = false;
						if tooltipData then
							lines = tooltipData.lines;
							leftText = lines[#lines].leftText;
							openable = leftText and leftText == ITEM_OPENABLE
							OPENABLE_ITEM[itemID] = openable;
						end
					end

					if openable then
						for callback in pairs(v) do
							if callback ~= "bagPosition" then
								callback(bag, slot)
							end
						end
					end
				end
			end

			self.queue = nil;
		end
	end

	function API.InquiryOpenableItem(itemID, callback)
		--Pre-exclude invalid item types

		if OPENABLE_ITEM[itemID] == false then
			return false
		end

		if not Processor.queue then
			Processor.queue = {};
		end

		if not Processor.queue[itemID] then
			Processor.queue[itemID] = {};
		end

		callback = callback or Nop;

		Processor.queue[itemID][callback] = true;

		Processor.t = 0;
		Processor:SetScript("OnUpdate", Processor.OnUpdate_Queue);
	end

	function API.DoesItemReallyExist(item)
		local a = item and GetItemInfoInstant(item);
		return a ~= nil
	end

	function API.IsItemContextToken(item)
		local _, _, _, _, _, classID, subClassID = GetItemInfoInstant(item);
		return classID == 5 and subClassID == 2
	end
end

do  -- Professions
	--/dump ProfessionsBook_GetSpellBookItemSlot(GetMouseFoci()[1]) --Used on ProfessionsBookFrame SpellButton

	local GetProfessions = GetProfessions;
	local GetProfessionInfo = GetProfessionInfo;
	local GetSpellBookItemType = (C_SpellBook and C_SpellBook.GetSpellBookItemType) or GetSpellBookItemInfo;

	function API.GetProfessionSpellInfo(professionOrderIndex)
		local prof1, prof2, archaeology, fishing, cooking = GetProfessions();
		local index;

		if professionOrderIndex == 2 then
			index = prof2;
		else
			index = prof1;
		end

		if not index then return end;

		local name, texture, rank, maxRank, numSpells, spellOffset, skillLine, rankModifier, specializationIndex, specializationOffset, skillLineName = GetProfessionInfo(index);
		if not spellOffset then return end;

		local buttonID = 1;     --PrimaryProfessionSpellButtonBottom
		local slotIndex = spellOffset + buttonID;
		local activeSpellBank = 0;  --Enum.SpellBookSpellBank.Player
		local itemType, actionID, spellID = GetSpellBookItemType(slotIndex, activeSpellBank);

		--Classic
		if not spellID then
			spellID = actionID;
		end

		local tbl = {
			spellID = spellID,
			texture = texture,
			name = name,
			slotIndex = slotIndex,
			activeSpellBank = activeSpellBank,
			skillLine = skillLine,
		};

		return tbl
	end

	if C_TradeSkillUI and C_TradeSkillUI.OpenTradeSkill then
		--Retail
		function API.OpenProfessionFrame(professionOrderIndex)
			local info = API.GetProfessionSpellInfo(professionOrderIndex);
			if info then
				local currBaseProfessionInfo = C_TradeSkillUI.GetBaseProfessionInfo();
				if (not currBaseProfessionInfo) or (currBaseProfessionInfo.professionID ~= info.skillLine) then
					C_TradeSkillUI.OpenTradeSkill(info.skillLine);
					--C_SpellBook.CastSpellBookItem(info.slotIndex, info.activeSpellBank);
				else
					C_TradeSkillUI.CloseTradeSkill();
				end
			end
		end
	else
		--Classic
		function API.OpenProfessionFrame(professionOrderIndex)
			local info = API.GetProfessionSpellInfo(professionOrderIndex);
			if info then
				CastSpell(info.slotIndex, "professions");
			end
		end
	end
	Redux_LootGlobals.OpenProfessionFrame = API.OpenProfessionFrame;
end

do  -- FrameUtil
	function API.RegisterFrameForEvents(frame, events)
		for i, event in ipairs(events) do
			frame:RegisterEvent(event);
		end
	end

	function API.UnregisterFrameForEvents(frame, events)
		for i, event in ipairs(events) do
			frame:UnregisterEvent(event);
		end
	end
end

do  -- Locale-dependent API
	local locale = GetLocale();
	if locale == "ruRU" then
		function API.GetItemCountFromText(text)
			--"r%s*[xх](%d+)" doesn't work
			local count = match(text, "r%s*x(%d+)");
			if not count then
				count = match(text, "r%s*х(%d+)");
			end
			if count then
				return tonumber(count)
			else
				return 1
			end
		end
	elseif locale == "zhCN" or locale == "zhTW" then
		function API.GetItemCountFromText(text)
			local count = match(text, "r%s*x(%d+)");
			if count then
				return tonumber(count)
			else
				return 1
			end
		end
	elseif locale == "frFR" then
		function API.GetItemCountFromText(text)
			local count = match(text, "|r[%s ]*x(%d+)");
			if count then
				return tonumber(count)
			else
				return 1
			end
		end
	else
		function API.GetItemCountFromText(text)
			local count = match(text, "|r%s*x(%d+)");
			if count then
				return tonumber(count)
			else
				return 1
			end
		end
	end

	if locale == "zhCN" or locale == "zhTW" then
		function API.RemoveTextBeforeColon(text)
			if find(text, ": ") then
				return match(text, ": (.+)");
			elseif find(text, "：") then
				return match(text, "：(.+)");
			else
				return text
			end
		end
	else
		function API.RemoveTextBeforeColon(text)
			if find(text, ":") then
				text = match(text, ":%s*(.+)");
			end

			if find(text, "- ") then
				text = match(text, "- (.+)");
			end

			return text
		end
	end
end

do  -- FocusSolver (Run something when being hovered long enough)
	local FocusSolverMixin = {};

	function FocusSolverMixin:OnUpdate(elapsed)
		self.t = self.t + elapsed;
		if self.t > self.delay then
			self.t = nil;
			self:SetScript("OnUpdate", nil);
			if self:IsObjectFocused() then
				if self.useModifierKeys then
					self:RegisterEvent("MODIFIER_STATE_CHANGED");
				end
				self.object:OnFocused();
			else
				self:UnregisterEvent("MODIFIER_STATE_CHANGED");
			end
		end
	end

	function FocusSolverMixin:Stop()
		self.t = nil;
		self:SetScript("OnUpdate", nil);
		self:UnregisterEvent("MODIFIER_STATE_CHANGED");
	end

	function FocusSolverMixin:SetFocus(object)
		self.object = object;
		if object then
			if not self.t then
				self:SetScript("OnUpdate", self.OnUpdate);
			end
			self.t = 0;
		else
			self:Stop();
		end
	end

	function FocusSolverMixin:OnEvent(event, ...)
		if event == "MODIFIER_STATE_CHANGED" then
			if self.object and self.object:IsMouseMotionFocus() then
				self.object:OnFocused();
			end
		end
	end

	function FocusSolverMixin:SetDelay(delay)
		self.delay = delay;
	end

	function FocusSolverMixin:SetUseModifierKeys(useModifierKeys)
		self.useModifierKeys = useModifierKeys;
	end

	function FocusSolverMixin:OnHide()
		self:Stop();
	end

	function FocusSolverMixin:IsObjectFocused()
		if self.object then
			return self.object:IsMouseMotionFocus() or (self.gamepadMode and self:IsObjectGamePadCursorFocused(self.object))
		end
	end

	function FocusSolverMixin:IsObjectGamePadCursorFocused(object)
		return false
	end

	function FocusSolverMixin:SetGamePadMode(enabled)
		self.gamepadMode = enabled;

		if enabled then
			if ConsolePort and ConsolePort.GetCursorNode then
				function self:IsObjectGamePadCursorFocused(object)
					return ConsolePort:GetCursorNode() == object
				end
			end
		end
	end

	function API.CreateFocusSolver(parent)
		local f = CreateFrame("Frame", nil, parent);
		API.Mixin(f, FocusSolverMixin);
		f:SetScript("OnHide", f.OnHide);
		f:SetDelay(0.05);
		return f
	end
end

do  -- Redux_Loot Settings
	local ModuleOptionFrames = {
		--[frame] = "CloseMethod" (function)
	};

	addon.AddModuleOptionExitMethod = function(frame, method)
		ModuleOptionFrames[frame] = method
	end

	addon.CloseAllModuleOptions = function()
		--return true: any closed
		for frame, method in pairs(ModuleOptionFrames) do
			if method(frame) then
				return true
			end
		end
		return false
	end

	addon.AnyShownModuleOptions = function()
		for frame in pairs(ModuleOptionFrames) do
			if (frame.IsShown and frame:IsShown()) then
				return true
			end
		end
	end
end


do  -- Instance -- Map
	local GetInstanceInfo = GetInstanceInfo;

	local function GetMapID()
		local instanceID = select(8, GetInstanceInfo());
		return instanceID
	end
	API.GetMapID = GetMapID;


	function API.IsInPvP()
		if C_PvP.IsActiveBattlefield and C_PvP.IsActiveBattlefield() then
			return true
		end
		local _, instanceType = GetInstanceInfo();
		return instanceType == "arena" or instanceType == "pvp"
	end


	function API.IsPlayerInInstance()
		local _, instanceType = GetInstanceInfo();
		if (not instanceType) or instanceType == "none" or instanceType == "neighborhood" or instanceType == "interior" then
			return false
		else
			return true
		end
	end
end


function API.GetItemCraftingQuality(item)
    if C_TradeSkillUI then
        local crafted = C_TradeSkillUI.GetItemCraftedQualityByItemInfo
        local reagent = C_TradeSkillUI.GetItemReagentQualityByItemInfo
        return (crafted and crafted(item)) or (reagent and reagent(item))
    end
end

function API.PrintMessage(message)
    print("|cffb8c8d1Redux: Loot|r " .. message)
end
