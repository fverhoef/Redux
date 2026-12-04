local _, addon = ...
local API = addon.API;
local L = addon.L;

local BUTTON_MIN_SIZE = 24;

local Mixin = API.Mixin;
local FadeFrame = API.UIFrameFade;

local tinsert = table.insert;
local floor = math.floor;
local ipairs = ipairs;
local unpack = unpack;
local time = time;
local GetTime = GetTime;
local IsMouseButtonDown = IsMouseButtonDown;
local PlaySound = PlaySound;
local GetSpellCharges = C_Spell.GetSpellCharges;
local C_Item = C_Item;
local GetItemCount = C_Item.GetItemCount;
local GetItemIconByID = C_Item.GetItemIconByID;
local GetCVarBool = C_CVar.GetCVarBool;
local GetCurrencyInfo = C_CurrencyInfo.GetCurrencyInfo;
local CreateFrame = CreateFrame;
local UIParent = UIParent;
local GameTooltip = GameTooltip;
local Secret_CanAccess = API.Secret_CanAccess;

local Def = {
	CheckboxTexture = "Interface/AddOns/Redux_Loot/Art/Frame/EditModeCheckbox.png",
	SliderTexture = "Interface/AddOns/Redux_Loot/Art/Frame/EditModeSlider.png",
	DropdownTexture = "Interface/AddOns/Redux_Loot/Art/Frame/EditModeDropdown.png",
};

local function DisableSharpening(texture)
	texture:SetTexelSnappingBias(0);
	texture:SetSnapToPixelGrid(false);
end
API.DisableSharpening = DisableSharpening;

local DelayedTooltip = CreateFrame("Frame");

do  -- Slice Frame
	local NineSliceLayouts = {
		WhiteBorder = true,
		WhiteBorderBlackBackdrop = true,
		Tooltip_Brown = true,
		Menu_Black = true,
		NineSlice_GenericBox = true,            --used by BackpackItemTracker
		NineSlice_GenericBox_Border = true,     --used by BackpackItemTracker
		NineSlice_GenericBox_Black = true,
		NineSlice_GenericBox_Black_Shadowed = true, --CustomSpellFlyout
		NineSlice_DarkBrownBox = true,

		Forever_NineSlice_GenericBox_Black_Shadowed = true,
	};

	local ThreeSliceLayouts = {
		GenericBox = true,
		WhiteBorder = true,
		WhiteBorderBlackBackdrop = true,
		Metal_Hexagon = true,
		Metal_Hexagon_Red = true,
		Phantom = true,
		CoinBox = true,
	};

	local SliceFrameMixin = {};

	--Use the new Texture Slicing   (https://warcraft.wiki.gg/wiki/Patch_10.2.0/API_changes)
	--The SlicedTexture is pixel-perfect but doesn't scale with parent, so we shelve this and observer Blizzard's implementation
	local function NiceSlice_CreatePieces(frame)
		if not frame.NineSlice then
			frame.NineSlice = frame:CreateTexture(nil, "BACKGROUND");
			--frame.NineSlice:SetTextureSliceMode(0); --Enum.UITextureSliceMode, 0 Stretched(Default)  1 Tiled
			--DisableSharpening(frame.NineSlice);
			frame.TestBG = frame:CreateTexture(nil, "OVERLAY");
			frame.TestBG:SetAllPoints(true);
			frame.TestBG:SetColorTexture(1, 0, 0, 0.5);
		end
	end

	local function NiceSlice_SetCornerSize(frame, a)
		frame.NineSlice:SetTextureSliceMargins(32, 32, 32, 32);
		local offset = 0;
		frame.NineSlice:ClearAllPoints();
		frame.NineSlice:SetPoint("TOPLEFT", frame, "TOPLEFT", -offset, offset);
		frame.NineSlice:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", offset, -offset);
	end

	local function NiceSlice_SetTexture(frame, texture)
		frame.NineSlice:SetTexture(texture);
	end

	function API.CreateThreeSliceTextures(parent, layer, sideWidth, sideHeight, sideOffset, file, disableSharpenging, useTrilinearFilter)
		local slices = {};
		slices[1] = parent:CreateTexture(nil, layer);
		slices[2] = parent:CreateTexture(nil, layer);
		slices[3] = parent:CreateTexture(nil, layer);
		slices[1]:SetPoint("LEFT", parent, "LEFT", -sideOffset, 0);
		slices[3]:SetPoint("RIGHT", parent, "RIGHT", sideOffset, 0);
		slices[2]:SetPoint("TOPLEFT", slices[1], "TOPRIGHT", 0, 0);
		slices[2]:SetPoint("BOTTOMRIGHT", slices[3], "BOTTOMLEFT", 0, 0);

		if sideWidth and sideHeight then
			slices[1]:SetSize(sideWidth, sideHeight);
			slices[3]:SetSize(sideWidth, sideHeight);
		end

		if file then
			local filter = useTrilinearFilter and "TRILINEAR" or "LINEAR";
			slices[1]:SetTexture(file, nil, nil, filter);
			slices[2]:SetTexture(file, nil, nil, filter);
			slices[3]:SetTexture(file, nil, nil, filter);
		end

		if disableSharpenging then
			DisableSharpening(slices[1]);
			DisableSharpening(slices[2]);
			DisableSharpening(slices[3]);
		end

		return slices
	end

	function SliceFrameMixin:CreatePieces(n)
		--[[
		if n == 9 then
			NiceSlice_CreatePieces(self);
			NiceSlice_SetCornerSize(self, 16);
			return
		end
		--]]

		if self.pieces then return end;
		self.pieces = {};
		self.numSlices = n;

		-- 1 2 3
		-- 4 5 6
		-- 7 8 9

		for i = 1, n do
			self.pieces[i] = self:CreateTexture(nil, "BORDER");
			DisableSharpening(self.pieces[i]);
			self.pieces[i]:ClearAllPoints();
		end

		self:SetCornerSize(16);

		if n == 3 then
			self.pieces[1]:SetPoint("CENTER", self, "LEFT", 0, 0);
			self.pieces[3]:SetPoint("CENTER", self, "RIGHT", 0, 0);
			self.pieces[2]:SetPoint("TOPLEFT", self.pieces[1], "TOPRIGHT", 0, 0);
			self.pieces[2]:SetPoint("BOTTOMRIGHT", self.pieces[3], "BOTTOMLEFT", 0, 0);

			self.pieces[1]:SetTexCoord(0, 0.25, 0, 1);
			self.pieces[2]:SetTexCoord(0.25, 0.75, 0, 1);
			self.pieces[3]:SetTexCoord(0.75, 1, 0, 1);

		elseif n == 9 then
			self.pieces[1]:SetPoint("CENTER", self, "TOPLEFT", 0, 0);
			self.pieces[3]:SetPoint("CENTER", self, "TOPRIGHT", 0, 0);
			self.pieces[7]:SetPoint("CENTER", self, "BOTTOMLEFT", 0, 0);
			self.pieces[9]:SetPoint("CENTER", self, "BOTTOMRIGHT", 0, 0);
			self.pieces[2]:SetPoint("TOPLEFT", self.pieces[1], "TOPRIGHT", 0, 0);
			self.pieces[2]:SetPoint("BOTTOMRIGHT", self.pieces[3], "BOTTOMLEFT", 0, 0);
			self.pieces[4]:SetPoint("TOPLEFT", self.pieces[1], "BOTTOMLEFT", 0, 0);
			self.pieces[4]:SetPoint("BOTTOMRIGHT", self.pieces[7], "TOPRIGHT", 0, 0);
			self.pieces[5]:SetPoint("TOPLEFT", self.pieces[1], "BOTTOMRIGHT", 0, 0);
			self.pieces[5]:SetPoint("BOTTOMRIGHT", self.pieces[9], "TOPLEFT", 0, 0);
			self.pieces[6]:SetPoint("TOPLEFT", self.pieces[3], "BOTTOMLEFT", 0, 0);
			self.pieces[6]:SetPoint("BOTTOMRIGHT", self.pieces[9], "TOPRIGHT", 0, 0);
			self.pieces[8]:SetPoint("TOPLEFT", self.pieces[7], "TOPRIGHT", 0, 0);
			self.pieces[8]:SetPoint("BOTTOMRIGHT", self.pieces[9], "BOTTOMLEFT", 0, 0);

			self.pieces[1]:SetTexCoord(0, 0.25, 0, 0.25);
			self.pieces[2]:SetTexCoord(0.25, 0.75, 0, 0.25);
			self.pieces[3]:SetTexCoord(0.75, 1, 0, 0.25);
			self.pieces[4]:SetTexCoord(0, 0.25, 0.25, 0.75);
			self.pieces[5]:SetTexCoord(0.25, 0.75, 0.25, 0.75);
			self.pieces[6]:SetTexCoord(0.75, 1, 0.25, 0.75);
			self.pieces[7]:SetTexCoord(0, 0.25, 0.75, 1);
			self.pieces[8]:SetTexCoord(0.25, 0.75, 0.75, 1);
			self.pieces[9]:SetTexCoord(0.75, 1, 0.75, 1);
		end
	end

	function SliceFrameMixin:SetCornerSize(a)
		if self.numSlices == 3 then
			self.pieces[1]:SetSize(a, 2*a);
			self.pieces[3]:SetSize(a, 2*a);
		elseif self.numSlices == 9 then
			--if true then
			--    NiceSlice_SetCornerSize(self, a);
			--    return
			--end
			self.pieces[1]:SetSize(a, a);
			self.pieces[3]:SetSize(a, a);
			self.pieces[7]:SetSize(a, a);
			self.pieces[9]:SetSize(a, a);
		end
	end

	function SliceFrameMixin:SetCornerSizeByScale(scale)
		self:SetCornerSize(16 * scale);
	end

	function SliceFrameMixin:SetTexture(tex)
		--if self.NineSlice then
		--    NiceSlice_SetTexture(self, tex);
		--    return
		--end
		for i = 1, #self.pieces do
			self.pieces[i]:SetTexture(tex);
		end
	end

	function SliceFrameMixin:SetDisableSharpening(state)
		for i = 1, #self.pieces do
			self.pieces[i]:SetSnapToPixelGrid(not state);
		end
	end

	function SliceFrameMixin:SetColor(r, g, b)
		for i = 1, #self.pieces do
			self.pieces[i]:SetVertexColor(r, g, b);
		end
	end

	function SliceFrameMixin:CoverParent(paddingH, paddingV)
		paddingH = paddingH or 0;
		paddingV = paddingV or paddingH;
		local parent = self:GetParent();
		if parent then
			self:ClearAllPoints();
			self:SetPoint("TOPLEFT", parent, "TOPLEFT", -paddingH, paddingV);
			self:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", paddingH, -paddingV);
		end
	end

	function SliceFrameMixin:ShowBackground(state)
		for _, piece in ipairs(self.pieces) do
			piece:SetShown(state);
		end
	end

	local function CreateNineSliceFrame(parent, layoutName)
		if not (layoutName and NineSliceLayouts[layoutName]) then
			layoutName = "WhiteBorder";
		end
		local f = CreateFrame("Frame", nil, parent);
		Mixin(f, SliceFrameMixin);
		f:CreatePieces(9);
		f:SetTexture("Interface/AddOns/Redux_Loot/Art/Frame/"..layoutName);
		f:ClearAllPoints();
		return f
	end
	addon.CreateNineSliceFrame = CreateNineSliceFrame;

	local function CreateThreeSliceFrame(parent, layoutName, frameType)
		if not (layoutName and ThreeSliceLayouts[layoutName]) then
			layoutName = "GenericBox";
		end
		frameType = frameType or "Frame";
		local f = CreateFrame(frameType, nil, parent);
		Mixin(f, SliceFrameMixin);
		f:CreatePieces(3);
		f:SetTexture("Interface/AddOns/Redux_Loot/Art/Frame/ThreeSlice_"..layoutName);
		f:ClearAllPoints();
		return f
	end
	addon.CreateThreeSliceFrame = CreateThreeSliceFrame;


	local function CreateTextureSlice(frame)
		if not frame.TextureSlice then
			frame.TextureSlice = frame:CreateTexture(nil, "BACKGROUND");
			frame.TextureSlice:SetTextureSliceMode(1); --Enum.UITextureSliceMode, 0 Stretched(Default)  1 Tiled
		end
		local pixelMargin = 1;
		frame.TextureSlice:SetTextureSliceMargins(pixelMargin, pixelMargin, pixelMargin, pixelMargin);
		local offset = 0;
		frame.TextureSlice:ClearAllPoints();
		frame.TextureSlice:SetPoint("TOPLEFT", frame, "TOPLEFT", -offset, offset);
		frame.TextureSlice:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", offset, -offset);
		frame.TextureSlice:SetTexture("Interface/AddOns/Redux_Loot/Art/Frame/PixelBorder_Dashed_Moving");
	end
	addon.CreateTextureSlice = CreateTextureSlice;
end

do  -- Checkbox
	local LABEL_OFFSET = 20;
	local BUTTON_HITBOX_MIN_WIDTH = 120;

	local SFX_CHECKBOX_ON = SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856;
	local SFX_CHECKBOX_OFF = SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF or 857;

	local CheckboxMixin = {};

	function CheckboxMixin:ShowTooltip()
		if self.tooltip then
			local f = GameTooltip;
			f:Hide();
			f:SetOwner(self, "ANCHOR_RIGHT");
			f:SetText(self.tooltipTitle or self.Label:GetText(), 1, 1, 1, 1, true);

			if type(self.tooltip) == "function" then
				f:AddLine(self.tooltip(), 1, 0.82, 0, true);
			else
				f:AddLine(self.tooltip, 1, 0.82, 0, true);
			end

			if self.tooltip2 then
				local tooltip2;
				if type(self.tooltip2) == "function" then
					tooltip2 = self.tooltip2();
				else
					tooltip2 = self.tooltip2;
				end
				if tooltip2 then
					f:AddLine(" ", 1, 0.82, 0, true);
					f:AddLine(tooltip2, 1, 0.82, 0, true);
				end
			end

			if self.restrictionInstance then
				f:AddLine(" ");
				f:AddLine(L["Restriction Instance"], 1, 0.282, 0, true);
			end

			f:Show();
		end
	end

	function CheckboxMixin:OnEnter()
		if IsMouseButtonDown() then return end;
		self:ShowTooltip();
		if self.onEnterFunc then
			self.onEnterFunc(self);
		end
	end

	function CheckboxMixin:OnLeave()
		GameTooltip:Hide();

		if self.onLeaveFunc then
			self.onLeaveFunc(self);
		end
	end

	function CheckboxMixin:OnClick()
		local newState;

		if self.dbKey then
			newState = not addon.GetDBBool(self.dbKey)
			addon.SetDBValue(self.dbKey, newState, true);
			self:SetChecked(newState);
		else
			newState = not self:GetChecked();
			self:SetChecked(newState);
			print("Redux_Loot: DB Key not assigned");
		end

		if self.onClickFunc then
			self.onClickFunc(self, newState);
		end

		if self.checked then
			PlaySound(SFX_CHECKBOX_ON);
		else
			PlaySound(SFX_CHECKBOX_OFF);
		end

		GameTooltip:Hide();

		if self.keepTooltipAfterClicks then
			if self:IsMouseMotionFocus() then
				self:ShowTooltip();
			end
		end
	end

	function CheckboxMixin:OnEnable()
		self.CheckedTexture:SetDesaturated(false);
		self.CheckedTexture:SetVertexColor(1, 1, 1);
		if self.useWhiteLabel then
			self.Label:SetTextColor(1, 1, 1);
		else
			self.Label:SetTextColor(1, 0.82, 0);
		end
	end

	function CheckboxMixin:OnDisable()
		self.CheckedTexture:SetDesaturated(true);
		self.CheckedTexture:SetVertexColor(0.5, 0.5, 0.5);
		self.Label:SetTextColor(0.5, 0.5, 0.5);
	end

	function CheckboxMixin:GetChecked()
		return self.checked
	end

	function CheckboxMixin:SetChecked(state)
		state = state or false;
		self.CheckedTexture:SetShown(state);
		self.checked = state;
	end

	function CheckboxMixin:UpdateChecked()
		if self.dbKey then
			self:SetChecked(addon.GetDBBool(self.dbKey));
		end
	end

	function CheckboxMixin:SetFixedWidth(width)
		self.fixedWidth = width;
		self:SetWidth(width);
	end

	function CheckboxMixin:SetMaxWidth(maxWidth)
		--this width includes box and label
		self.Label:SetWidth(maxWidth - LABEL_OFFSET);
		self:SetWidth(maxWidth);
	end

	function CheckboxMixin:SetLabel(label)
		self.Label:SetText(label);
		local width = self.Label:GetWrappedWidth() + LABEL_OFFSET;
		local height = self.Label:GetHeight();
		local lines = self.Label:GetNumLines();

		self.Label:ClearAllPoints();
		if lines > 1 then
			self.Label:SetPoint("TOPLEFT", self, "TOPLEFT", LABEL_OFFSET, -4);
		else
			self.Label:SetPoint("LEFT", self, "LEFT", LABEL_OFFSET, 0);
		end

		if self.fixedWidth then
			return self.fixedWidth
		else
			self:SetWidth(math.max(BUTTON_HITBOX_MIN_WIDTH, width));
			return width
		end
	end

	function CheckboxMixin:GetWidgetHeight()
		return math.max(BUTTON_MIN_SIZE, math.ceil(self.Label:GetHeight() + 4));
	end

	function CheckboxMixin:SetData(data)
		self.dbKey = data.dbKey;
		self.tooltip = data.tooltip;
		self.tooltip2 = data.tooltip2;
		self.tooltipTitle = data.tooltipTitle;
		self.onClickFunc = data.onClickFunc;
		self.onEnterFunc = data.onEnterFunc;
		self.onLeaveFunc = data.onLeaveFunc;
		self.keepTooltipAfterClicks = data.keepTooltipAfterClicks;
		self.restrictionInstance = data.restrictionInstance;
		self.parentDBKey = data.parentDBKey;
		self.shouldEnableOption = data.shouldEnableOption;

		self:UpdateChecked();

		if data.label then
			return self:SetLabel(data.label)
		else
			return 0
		end
	end

	local function CreateCheckbox(parent)
		local b = CreateFrame("Button", nil, parent);
		b:SetSize(BUTTON_MIN_SIZE, BUTTON_MIN_SIZE);

		b.Label = b:CreateFontString(nil, "OVERLAY", "GameFontNormal");
		b.Label:SetJustifyH("LEFT");
		b.Label:SetJustifyV("TOP");
		b.Label:SetTextColor(1, 0.82, 0);  --labelcolor
		b.Label:SetPoint("LEFT", b, "LEFT", LABEL_OFFSET, 0);
		b.Label:SetMaxLines(1);

		b.Border = b:CreateTexture(nil, "ARTWORK");
		b.Border:SetTexture(Def.CheckboxTexture);
		b.Border:SetTexCoord(0, 0.5, 0, 0.5);
		b.Border:SetPoint("CENTER", b, "LEFT", 8, 0);
		b.Border:SetSize(32, 32);
		DisableSharpening(b.Border);

		b.CheckedTexture = b:CreateTexture(nil, "OVERLAY");
		b.CheckedTexture:SetTexture(Def.CheckboxTexture);
		b.CheckedTexture:SetTexCoord(0.5, 0.75, 0.5, 0.75);
		b.CheckedTexture:SetPoint("CENTER", b.Border, "CENTER", 0, 0);
		b.CheckedTexture:SetSize(16, 16);
		DisableSharpening(b.CheckedTexture);
		b.CheckedTexture:Hide();

		b.Highlight = b:CreateTexture(nil, "HIGHLIGHT");
		b.Highlight:SetTexture(Def.CheckboxTexture);
		b.Highlight:SetTexCoord(0, 0.5, 0.5, 1);
		b.Highlight:SetPoint("CENTER", b.Border, "CENTER", 0, 0);
		b.Highlight:SetSize(32, 32);
		b.Highlight:SetBlendMode("ADD");
		b.Highlight:SetVertexColor(0.5, 0.5, 0.5);
		DisableSharpening(b.Highlight);

		Mixin(b, CheckboxMixin);
		b:SetScript("OnClick", CheckboxMixin.OnClick);
		b:SetScript("OnEnter", CheckboxMixin.OnEnter);
		b:SetScript("OnLeave", CheckboxMixin.OnLeave);
		b:SetScript("OnEnable", CheckboxMixin.OnEnable);
		b:SetScript("OnDisable", CheckboxMixin.OnDisable);

		return b
	end

	addon.CreateCheckbox = CreateCheckbox;
end

do  -- TokenFrame   -- Money   -- Coin
	local TOKEN_TYPE_CURRENCY = 0;
	local TOKEN_TYPE_ITEM = 1;

	local TOKEN_FRAME_SIDE_PADDING = 8;
	local TOKEN_FRAME_BUTTON_PADDING = 6;
	local TOKEN_BUTTON_TEXT_ICON_GAP = 0;
	local TOKEN_BUTTON_ICON_SIZE = 12;
	local TOKEN_BUTTON_HEIGHT = 16;

	local COIN_TYPE_GAP = 4;
	local COIN_TEXTURE_SIZE = 13;
	local COLORBLIND_TEXT_GAP = 0;
	local AMOUNT_COIN_GAP = 0;

	local NUMBER_K = L["Number Thousands"];
	local NUMBER_M = L["Number Millions"];

	local BreakUpLargeNumbers = BreakUpLargeNumbers;
	local GetMoney = GetMoney;


	local MoneyDisplayMixin = {};


	function MoneyDisplayMixin:SetSimplified(simplified, noUpdate)
		self.isSimplified = simplified;
		if not noUpdate then
			self:Layout();
		end
	end

	function MoneyDisplayMixin:ClearAmount()
		self.Amount1:SetText("");
		self.Amount2:SetText("");
		self.Amount3:SetText("");
		self.Symbol1:Hide();
		self.Symbol2:Hide();
		self.Symbol3:Hide();
	end

	function MoneyDisplayMixin:Layout()
		local gold = floor(self.rawCopper / 10000);
		local silver = floor((self.rawCopper - gold * 10000) / 100);
		local copper = floor(self.rawCopper - gold * 10000 - silver * 100);

		self:ClearAmount();

		local coinIndex = 0;

		if self.isSimplified then
			local showSilver = false;

			if gold > 0 then
				local abbrev;

				if gold >= 10000000 then    --15M 10,000,000
					gold = floor(gold / 1000000);
					gold = gold;
					abbrev = NUMBER_M;
				elseif gold >= 1000000 then --1.5M 1,000,000
					gold = floor(gold / 100000) / 10;
					abbrev = NUMBER_M;
				elseif gold >= 10000 then  --150K 15K 10,000
					gold = floor(gold / 1000);
					abbrev = NUMBER_K;
				else
					showSilver = true;
				end

				coinIndex = coinIndex + 1;
				if abbrev then
					self:SetGoldAmount(coinIndex, gold..abbrev);
				else
					self:SetGoldAmount(coinIndex, gold);
				end
			else
				showSilver = true;
			end

			local showCopper = gold <= 0;

			if showSilver and silver > 0 then
				coinIndex = coinIndex + 1;
				self:SetSilverAmount(coinIndex, silver);
			end

			if showCopper and (copper > 0 or self.rawCopper == 0) then
				coinIndex = coinIndex + 1;
				self:SetCopperAmount(coinIndex, copper);
			end
		else
			if gold > 0 then
				coinIndex = coinIndex + 1;
				self:SetGoldAmount(coinIndex, BreakUpLargeNumbers(gold));
			end

			if silver > 0 or (gold > 0 and self.showCopperDuringAnimation) then
				coinIndex = coinIndex + 1;
				self:SetSilverAmount(coinIndex, silver);
			end

			if copper > 0 or self.showCopperDuringAnimation then
				coinIndex = coinIndex + 1;
				self:SetCopperAmount(coinIndex, copper);
			end
		end


		--Sizing
		local width;

		self.Amount1:SetPoint("LEFT", self, "LEFT", 0, 0);
		width = self.Amount1:GetWrappedWidth() + self.valueSymbolGap;
		self.Symbol1:SetPoint("LEFT", self, "LEFT", width, 0);

		if self.colorblindMode then
			width = width + COLORBLIND_TEXT_GAP;
		else
			width = width + COIN_TEXTURE_SIZE + AMOUNT_COIN_GAP;
		end

		if coinIndex >= 2 then
			width = width + COIN_TYPE_GAP;
			self.Amount2:SetPoint("LEFT", self, "LEFT", width, 0);
			width = width + self.Amount2:GetWrappedWidth() + self.valueSymbolGap;
			self.Symbol2:SetPoint("LEFT", self, "LEFT", width, 0);
			if self.colorblindMode then
				width = width + COLORBLIND_TEXT_GAP;
			else
				width = width + COIN_TEXTURE_SIZE + AMOUNT_COIN_GAP;
			end
		end

		if coinIndex >= 3 then
			width = width + COIN_TYPE_GAP;
			self.Amount3:SetPoint("LEFT", self, "LEFT", width, 0);
			width = width + self.Amount3:GetWrappedWidth() + self.valueSymbolGap;
			self.Symbol3:SetPoint("LEFT", self, "LEFT", width, 0);
			if self.colorblindMode then
				width = width + COLORBLIND_TEXT_GAP;
			else
				width = width + COIN_TEXTURE_SIZE;
			end
		end

		if self.colorblindMode then
			width = width - COLORBLIND_TEXT_GAP;
		end

		width = floor(width + 0.5);
		self:SetWidth(width);
		return width
	end

	function MoneyDisplayMixin:SetTextureGold(texture)
		texture:SetTexCoord(0, 0.25, 0, 1);
		texture:Show();
	end

	function MoneyDisplayMixin:SetTextureSilver(texture)
		texture:SetTexCoord(0.25, 0.5, 0, 1);
		texture:Show();
	end

	function MoneyDisplayMixin:SetTextureCopper(texture)
		texture:SetTexCoord(0.5, 0.75, 0, 1);
		texture:Show();
	end

	function MoneyDisplayMixin:ShowPlayerMoney()
		return self:SetAmount(GetMoney());
	end

	function MoneyDisplayMixin:SetAmount(rawCopper, playerMoney, minusMoney)
		self.rawCopper = rawCopper or 0;

		local color;

		if playerMoney then
			if playerMoney < rawCopper then
				color = 1;
			end
		elseif minusMoney then
			color = 2;
		end

		if not color then
			color = 0;
		end

		if self.color ~= color then
			self.color = color;
			if color == 1 then
				self.Amount1:SetTextColor(0.6, 0.6, 0.6);
				self.Amount2:SetTextColor(0.6, 0.6, 0.6);
				self.Amount3:SetTextColor(0.6, 0.6, 0.6);
			elseif color == 2 then
				self.Amount1:SetTextColor(1.000, 0.125, 0.125);
				self.Amount2:SetTextColor(1.000, 0.125, 0.125);
				self.Amount3:SetTextColor(1.000, 0.125, 0.125);
			else
				self.Amount1:SetTextColor(1, 1, 1);
				self.Amount2:SetTextColor(1, 1, 1);
				self.Amount3:SetTextColor(1, 1, 1);
			end
		end

		return self:Layout();
	end

	function MoneyDisplayMixin:GetAmount()
		return self.rawCopper or 0
	end

	function MoneyDisplayMixin:OnUpdate_AnimateValue(elapsed)
		self.totalTime = self.totalTime + elapsed;
		self.updateTime = self.updateTime + elapsed;

		if self.totalTime > 0.8 then
			self.fromCopper = self.toCopper;
			self:SetScript("OnUpdate", nil);
			self:SetAmount(self.toCopper);
			self.totalTime = nil;
			self.updateTime = nil;
		else
			if self.updateTime > 0.05 then
				self.newValue = self.deltaLerp(self.fromCopper, self.toCopper, 0.2, self.updateTime);
				local delta = self.newValue - self.fromCopper;
				if delta < 10 and delta > -10 then
					self.totalTime = 1;
				else
					self.fromCopper = self.newValue;
					self.updateTime = self.updateTime - 0.05;
					local _rawCopper = self.rawCopper;
					self:SetAmount(self.fromCopper);
					self.rawCopper = _rawCopper;
				end
			end
		end
	end

	function MoneyDisplayMixin:SetAmountByDelta(addRawCopper, animte)
		if animte then
			if not self.fromCopper then
				self.fromCopper = 0;
			end
			self.rawCopper = self:GetAmount() + addRawCopper;
			self.toCopper = self.rawCopper;
			self.updateTime = 0;
			self.totalTime = 0;
			local copper = self.toCopper % 10000;
			self.showCopperDuringAnimation = floor(copper) > 0;
			self:SetScript("OnUpdate", self.OnUpdate_AnimateValue);
		else
			self.fromCopper = self:GetAmount() + addRawCopper;
			self.showCopperDuringAnimation = nil;
			self:SetAmount(self.fromCopper);
		end
	end

	function MoneyDisplayMixin:SetGoldAmount(coinIndex, amount)
		if self.colorblindMode then
			self["Amount"..coinIndex]:SetText(amount..self.goldSymbol);
			self["Symbol"..coinIndex]:Hide();
		else
			self["Amount"..coinIndex]:SetText(amount);
			self:SetTextureGold(self["Symbol"..coinIndex]);
		end
	end

	function MoneyDisplayMixin:SetSilverAmount(coinIndex, amount)
		if self.colorblindMode then
			self["Amount"..coinIndex]:SetText(amount..self.silverSymbol);
			self["Symbol"..coinIndex]:Hide();
		else
			self["Amount"..coinIndex]:SetText(amount);
			self:SetTextureSilver(self["Symbol"..coinIndex]);
		end
	end

	function MoneyDisplayMixin:SetCopperAmount(coinIndex, amount)
		if self.colorblindMode then
			self["Amount"..coinIndex]:SetText(amount..self.copperSymbol);
			self["Symbol"..coinIndex]:Hide();
		else
			self["Amount"..coinIndex]:SetText(amount);
			self:SetTextureCopper(self["Symbol"..coinIndex]);
		end
	end

	function MoneyDisplayMixin:OnShow()
		self.colorblindMode = GetCVarBool("colorblindMode");
	end

	local function CreateMoneyDisplay(parent, numberFont)
		local f = CreateFrame("Frame", nil, parent);
		f:SetHeight(16);
		f:SetWidth(32);
		Mixin(f, MoneyDisplayMixin);

		f.rawCopper = 0;

		local fontObject = numberFont or "NumberFontNormal";

		f.Amount1 = f:CreateFontString(nil, "OVERLAY", fontObject);
		f.Amount2 = f:CreateFontString(nil, "OVERLAY", fontObject);
		f.Amount3 = f:CreateFontString(nil, "OVERLAY", fontObject);

		f.Amount1:SetJustifyH("LEFT");
		f.Amount2:SetJustifyH("LEFT");
		f.Amount3:SetJustifyH("LEFT");

		local iconSize = COIN_TEXTURE_SIZE;

		f.Symbol1 = f:CreateTexture(nil, "OVERLAY");
		f.Symbol1:SetSize(iconSize, iconSize);
		f.Symbol1:SetTexture("Interface/AddOns/Redux_Loot/Art/BackpackItemTracker/CoinSymbol");
		f.Symbol1:SetTexCoord(0, 0.25, 0, 1);

		f.Symbol2 = f:CreateTexture(nil, "OVERLAY");
		f.Symbol2:SetSize(iconSize, iconSize);
		f.Symbol2:SetTexture("Interface/AddOns/Redux_Loot/Art/BackpackItemTracker/CoinSymbol");
		f.Symbol2:SetTexCoord(0, 0.25, 0, 1);

		f.Symbol3 = f:CreateTexture(nil, "OVERLAY");
		f.Symbol3:SetSize(iconSize, iconSize);
		f.Symbol3:SetTexture("Interface/AddOns/Redux_Loot/Art/BackpackItemTracker/CoinSymbol");
		f.Symbol3:SetTexCoord(0, 0.25, 0, 1);

		f:SetTextureGold(f.Symbol1);
		f:SetTextureSilver(f.Symbol2);
		f:SetTextureCopper(f.Symbol3);

		f.goldSymbol = GOLD_AMOUNT_SYMBOL or "g";
		f.silverSymbol = SILVER_AMOUNT_SYMBOL or "s";
		f.copperSymbol = COPPER_AMOUNT_SYMBOL or "c";

		f.valueSymbolGap = 2;
		f.deltaLerp = API.DeltaLerp;

		f:SetScript("OnShow", f.OnShow);
		f:OnShow();

		return f
	end
	addon.CreateMoneyDisplay = CreateMoneyDisplay;


	local TokenDisplayMixin = {};
	local ITEM_COUNT_HANDLED_ALIENT;

	local function CreateTokenDisplay(parent, layoutName)
		local f = addon.CreateThreeSliceFrame(parent, layoutName);
		f:SetHeight(16);
		f:SetWidth(32);
		Mixin(f, TokenDisplayMixin);
		f.tokens = {};
		f.tokenButtons = {};

		f:SetScript("OnHide", f.OnHide);
		f:SetScript("OnEvent", f.OnEvent);

		return f
	end
	addon.CreateTokenDisplay = CreateTokenDisplay;

	function TokenDisplayMixin:AddCurrency(currencyID)
		for i, tokenInfo in ipairs(self.tokens) do
			if tokenInfo[1] == TOKEN_TYPE_CURRENCY and tokenInfo[2] == currencyID then
				return
			end
		end

		tinsert(self.tokens, {TOKEN_TYPE_CURRENCY, currencyID});
		self:Update();
	end

	function TokenDisplayMixin:RemoveCurrency(currencyID)
		local anyChange = false;

		for i, tokenInfo in ipairs(self.tokens) do
			if tokenInfo[1] == TOKEN_TYPE_CURRENCY and tokenInfo[2] == currencyID then
				table.remove(self.tokens, i);
				anyChange = true;
				break
			end
		end

		if anyChange then
			self:Update();
		end
	end

	function TokenDisplayMixin:AddItem(itemID)
		for i, tokenInfo in ipairs(self.tokens) do
			if tokenInfo[1] == TOKEN_TYPE_ITEM and tokenInfo[2] == itemID then
				return
			end
		end

		tinsert(self.tokens, {TOKEN_TYPE_ITEM, itemID});
		self:Update();
	end

	function TokenDisplayMixin:SetTokens(tokens)
		self.tokens = {};

		--[[
		local n = select('#', ...);
		local tokenInfo;

		for i = 1, n do
			tokenInfo = select(i, ...);
			tinsert(self.tokens, tokenInfo);
		end
		--]]

		if tokens and #tokens > 0 then
			if type(tokens[1]) == "table" then
				self.tokens = tokens;
			else
				self.tokens[1] = tokens;
			end
		end

		self:Update();
	end


	local function CheckOtherItemAddOns()
		ITEM_COUNT_HANDLED_ALIENT = false;
		local addons = {
			"Syndicator", "Bagnon",
			"ElvUI", "NDui",
		};
		local IsAddOnLoaded = C_AddOns.IsAddOnLoaded;
		for _, name in ipairs(addons) do
			if IsAddOnLoaded(name) then
				ITEM_COUNT_HANDLED_ALIENT = true;
				return
			end
		end
	end

	local function AppendItemCount(tooltip, itemID, questionableData)
		if ITEM_COUNT_HANDLED_ALIENT == nil then
			CheckOtherItemAddOns();
		end

		if ITEM_COUNT_HANDLED_ALIENT then
			return
		end

		local inBag = GetItemCount(itemID);
		local total = GetItemCount(itemID, true, false, true, true);
		local inBank = total - inBag;

		local text = L["Num Items In Bag Format"]:format(inBag);

		if inBank > 0 then
			text = text.."    "..L["Num Items In Bank Format"]:format(inBank);
		end

		tooltip:AddLine(text, 1, 0.82, 0, true);
		if questionableData and total > 0 then
			tooltip:AddLine(L["Questionable Item Count Tooltip"], 0.5, 0.5, 0.5, true);
		end
		tooltip:Show();

		return true
	end

	local function TokenButton_OnEnter(self)
		self.UpdateTooltip = nil;

		GameTooltip:SetOwner(self, "ANCHOR_RIGHT");
		if self.tokenType == 0 and self.currencyID then
			GameTooltip:SetCurrencyByID(self.currencyID);
		elseif self.tokenType == 1 and self.item then
			if self.merchantSlot and self.metchantCostIndex then
				GameTooltip:SetMerchantCostItem(self.merchantSlot, self.metchantCostIndex)
			elseif self.link or type(self.item) == "string" then
				GameTooltip:SetHyperlink(self.link or self.item);
			else
				GameTooltip:SetItemByID(self.item);
			end
			if not AppendItemCount(GameTooltip, self.item, self.questionableData) then
				GameTooltip:Show();
			end
			self.UpdateTooltip = function()
				TokenButton_OnEnter(self)
			end
		else
			GameTooltip:Hide();
		end
	end

	local function TokenButton_OnLeave(self)
		self.UpdateTooltip = nil;
		GameTooltip:Hide();
	end

	local function TokenButton_OnClick(self)
		if (not self.owner.clickable) or InCombatLockdown() then return end;

		if IsModifiedClick("CHATLINK") then
			local link;
			if self.tokenType == 0 and self.currencyID then
				link = C_CurrencyInfo.GetCurrencyLink(self.currencyID);
			elseif self.tokenType == 1 and self.item then
				local _;
				_, link = C_Item.GetItemInfo(self.item);
			end
			local linkedToChat = link and HandleModifiedItemClick(link);
			if linkedToChat then
				return
			end
		end

		if self.tokenType == 0 and self.currencyID then
			API.ToggleBlizzardTokenUIIfWarbandCurrency(self.currencyID);

			--[[    --Taint!!
			C_Timer.After(0, function()
				if not InCombatLockdown() then
					local function FindSelectedTokenButton(elementData)
						return elementData.currencyID == self.currencyID;
					end
					TokenFrame.ScrollBox:ScrollToElementDataByPredicate(FindSelectedTokenButton);
				end
			end);
			--]]
		end
	end

	function TokenDisplayMixin:SetupTokenButton(tokenButton, currencyData, currencyInfoCache)
		local tokenType = currencyData[1];
		local id = currencyData[2];

		--For Vendors
		local numRequired = currencyData[3];
		local icon = currencyData[4];
		local link = currencyData[5];
		local quantity;
		local grayColor = false;    --0.6   NumberFontNormalRightGray

		tokenButton.tokenType = tokenType;
		tokenButton.link = link;
		tokenButton.merchantSlot = currencyData[6];
		tokenButton.metchantCostIndex = currencyData[7];
		tokenButton.questionableData = nil;

		if tokenType == TOKEN_TYPE_CURRENCY then
			--Currency
			self.anyCurrency = true;
			tokenButton.currencyID = id;
			tokenButton.item = nil;

			local info;

			if currencyInfoCache then
				if currencyInfoCache[id] then
					info = currencyInfoCache[id];
				else
					info = GetCurrencyInfo(id);
					currencyInfoCache[id] = info;
				end
			else
				info = GetCurrencyInfo(id);
			end

			icon = info.iconFileID;
			quantity = info.quantity;

		elseif tokenType == TOKEN_TYPE_ITEM then
			--Item
			self.anyItem = true;
			tokenButton.currencyID = nil;
			tokenButton.item = id;
			icon = GetItemIconByID(id)

			if type(id) == "string" then
				--here "id" can be itemlink, but the count may not be accurate
				tokenButton.questionableData = true;
			end

			if self.includeBank then
				quantity = GetItemCount(id, true, false, true, true);
			else
				quantity = GetItemCount(id);
			end
		end

		if quantity then
			tokenButton.Icon:SetTexture(icon);
			if numRequired then
				tokenButton.Count:SetText(BreakUpLargeNumbers(numRequired));
			else
				tokenButton.Count:SetText(BreakUpLargeNumbers(quantity));
			end
			if numRequired and numRequired > quantity then
				grayColor = true;
			end
		else
			tokenButton.Icon:SetTexture(134400);   --question mark
			tokenButton.Count:SetText("??");
		end

		if grayColor then
			tokenButton.Count:SetTextColor(0.6, 0.6, 0.6);
			tokenButton.Icon:SetVertexColor(0.6, 0.6, 0.6);
		else
			tokenButton.Count:SetTextColor(1, 1, 1);
			tokenButton.Icon:SetVertexColor(1, 1, 1);
		end

		--update width
		local span = TOKEN_BUTTON_ICON_SIZE + TOKEN_BUTTON_TEXT_ICON_GAP + floor(tokenButton.Count:GetWrappedWidth() + 0.5);
		tokenButton:SetWidth(span);
		return span
	end

	function TokenDisplayMixin:AcquireTokenButton(index)
		if not self.tokenButtons[index] then
			local button = CreateFrame("Button", nil, self);
			button.owner = self;
			button:SetSize(TOKEN_BUTTON_ICON_SIZE, TOKEN_BUTTON_HEIGHT);

			button.Icon = button:CreateTexture(nil, "ARTWORK");
			button.Icon:SetPoint("RIGHT", button, "RIGHT", 0, 0);
			button.Icon:SetSize(TOKEN_BUTTON_ICON_SIZE, TOKEN_BUTTON_ICON_SIZE);
			button.Icon:SetTexCoord(0.0625, 0.9375, 0.0625, 0.9375);

			button.Count = button:CreateFontString(nil, "ARTWORK", self.numberFont or "GameFontHighlightSmall");
			button.Count:SetJustifyH("RIGHT");
			button.Count:SetPoint("RIGHT", button.Icon, "LEFT", -TOKEN_BUTTON_TEXT_ICON_GAP, 0);

			button:SetScript("OnEnter", TokenButton_OnEnter);
			button:SetScript("OnLeave", TokenButton_OnLeave);
			button:SetScript("OnClick", TokenButton_OnClick);

			self.tokenButtons[index] = button;
		end

		return self.tokenButtons[index]
	end

	function TokenDisplayMixin:Update()
		local numTokens = #self.tokens;
		local button;

		local totalWidth = TOKEN_FRAME_SIDE_PADDING;
		local buttonWidth;

		self:ListenEvents(true);

		if self.useMoneyFrame and self.MoneyFrame then
			self.MoneyFrame:SetPoint("LEFT", self, "LEFT", totalWidth, 0);
			totalWidth = totalWidth + self.MoneyFrame:ShowPlayerMoney();
			totalWidth = totalWidth + TOKEN_FRAME_BUTTON_PADDING;

			if numTokens > 0 then
				totalWidth = totalWidth + TOKEN_FRAME_BUTTON_PADDING;
			end
		end

		for i, tokenInfo in ipairs(self.tokens) do
			button = self:AcquireTokenButton(i);
			button:Show();
			button:SetPoint("LEFT", self, "LEFT", totalWidth, 0);
			buttonWidth = self:SetupTokenButton(button, tokenInfo);
			totalWidth = totalWidth + buttonWidth + TOKEN_FRAME_BUTTON_PADDING;
		end

		totalWidth = totalWidth - TOKEN_FRAME_BUTTON_PADDING + TOKEN_FRAME_SIDE_PADDING;
		if totalWidth < TOKEN_BUTTON_ICON_SIZE then
			totalWidth = TOKEN_BUTTON_ICON_SIZE;
		end
		self:SetWidth(totalWidth);

		for i = numTokens + 1, #self.tokenButtons do
			self.tokenButtons[i]:Hide();
		end

		if self.anyCurrency then
			self:RegisterEvent("CURRENCY_DISPLAY_UPDATE");
		end

		if self.anyItem then
			self:RegisterEvent("BAG_UPDATE");
		end
	end

	function TokenDisplayMixin:SetFrameOwner(owner, position, offsetX, offsetY, frameStrata)
		--local b = owner:GetBottom();
		--local r = owner:GetRight();
		offsetX = offsetX or 0;
		offsetY = offsetY or 0;

		self:ClearAllPoints();
		self:SetFrameStrata(frameStrata or "FULLSCREEN");

		local realParent = owner;   --UIParent

		if position == "BOTTOMRIGHT" then
			self:SetPoint("BOTTOMRIGHT", realParent, "BOTTOMRIGHT", offsetX, offsetY);
			--f:SetPoint("CENTER", UIParent, "BOTTOM", 0, 64)
		elseif position == "BOTTOM" then
			self:SetPoint("BOTTOM", realParent, "BOTTOM", offsetX, offsetY);
		elseif position == "BOTTOMLEFT" then
			self:SetPoint("BOTTOMLEFT", realParent, "BOTTOMLEFT", offsetX, offsetY);
		end

		self:Show();
	end

	function TokenDisplayMixin:DisplayCurrencyOnFrame(tokens, owner, position, offsetX, offsetY)
		self:SetFrameOwner(owner, position, offsetX, offsetY);
		self:SetTokens(tokens);
	end

	function TokenDisplayMixin:DisplayMerchantPriceOnFrame(tokens, owner, offsetX, offsetY, merchantSlotIndexList)
		local position = "BOTTOMRIGHT";
		local fullyLoaded = true;
		if merchantSlotIndexList then
			--We use C_Tooltip.GetMerchantCostItem to get the real itemlink b/c GetMerchantItemCostItem only returns the basic itemlink
			local GetMerchantCostItem = C_TooltipInfo.GetMerchantCostItem;
			local numCost, slot;
			local uniqueLinks = {};
			for _, v in ipairs(merchantSlotIndexList) do
				slot, numCost = v[1], v[2];
				if numCost > 0 then
					for costIndex = 1, numCost do
						local info = GetMerchantCostItem(slot, costIndex);
						local itemLevel = 0;
						if info and info.hyperlink then
							for _, line in ipairs(info.lines) do
								if line.itemLevel then
									itemLevel = line.itemLevel;
									break
								end
							end
							uniqueLinks[info.hyperlink] = itemLevel;
						else
							fullyLoaded = false;
						end
					end
				end
			end
			local linkList = {};
			for link, itemLevel in pairs(uniqueLinks) do
				tinsert(linkList, {link, itemLevel});
			end

			table.sort(linkList, function(a, b)
				--Sort by itemLevel then link
				if a[2] ~= b[2] and a[2] > 0 and b[2] > 0 then
					return a[2] < b[2]
				end
				return a[1] < b[1]
			end);

			tokens = {};
			local match = string.match;
			local currencyType;
			local id;
			for i, v in ipairs(linkList) do
				local hyperlink = v[1];
				id = match(hyperlink, "currency:(%d+)");
				if id then
					currencyType = 0;
					id = tonumber(id);
					tokens[i] = {currencyType, id, nil, nil, hyperlink};
				else    --item
					currencyType = 1;
					tokens[i] = {currencyType, hyperlink, nil, nil, hyperlink};
				end
			end
		end

		self:DisplayCurrencyOnFrame(tokens, owner, position, offsetX, offsetY);
		return fullyLoaded
	end

	function TokenDisplayMixin:ShowMoneyFrame(state)
		if state and not self.MoneyFrame then
			self.MoneyFrame = CreateMoneyDisplay(self);
		end

		self.useMoneyFrame = state;
		if self.MoneyFrame then
			self.MoneyFrame:SetShown(state);
		end
	end

	function TokenDisplayMixin:HideTokenFrame()
		if self:IsShown() then
			self:Hide();
			self:ClearAllPoints();
		end
	end

	function TokenDisplayMixin:ListenEvents(state)
		if state then
			self:RegisterEvent("BAG_UPDATE");
			self:RegisterEvent("CURRENCY_DISPLAY_UPDATE");
			if self.useMoneyFrame then
				self:RegisterEvent("PLAYER_MONEY");
			end
		else
			self:UnregisterEvent("BAG_UPDATE");
			self:UnregisterEvent("CURRENCY_DISPLAY_UPDATE");
			self:UnregisterEvent("PLAYER_MONEY");
		end
	end

	function TokenDisplayMixin:OnHide()
		self:ListenEvents(false);
		self:SetScript("OnUpdate", nil);
	end

	local function Update_Delay(self, elapsed)
		self.t = self.t + elapsed;
		if self.t >= 0.2 then
			self.t = 0;
			self:SetScript("OnUpdate", nil);
			self:Update();
		end
	end

	function TokenDisplayMixin:RequestUpdate()
		if not self:IsVisible() then return end;

		self.t = 0;
		self:SetScript("OnUpdate", Update_Delay);
	end

	function TokenDisplayMixin:OnEvent(event)
		self:ListenEvents(false);
		self:RequestUpdate();
	end

	function TokenDisplayMixin:SetIncludeBank(includeBank)
		self.includeBank = includeBank == true;
	end

	function TokenDisplayMixin:SetButtonClickable(state)
		--Click to open WoW's TokenFrame
		self.clickable = state;
	end


	--For Merchant Vendor Item Price
	--Update is controlled by a shared event listener
	local PriceDisplayMixin = {};
	PriceDisplayMixin.SetupTokenButton = TokenDisplayMixin.SetupTokenButton;
	PriceDisplayMixin.AcquireTokenButton = TokenDisplayMixin.AcquireTokenButton;
	PriceDisplayMixin.SetFrameOwner = TokenDisplayMixin.SetFrameOwner;
	PriceDisplayMixin.ShowMoneyFrame = TokenDisplayMixin.ShowMoneyFrame;
	PriceDisplayMixin.SetIncludeBank = TokenDisplayMixin.SetIncludeBank;

	function PriceDisplayMixin:SetMoneyAndAltCurrency(rawCopper, altCurrency, playerMoney)
		rawCopper = rawCopper or 0;

		if rawCopper > 0 then
			self:ShowMoneyFrame(true);
			self.MoneyFrame:SetAmount(rawCopper, playerMoney);
		else
			self:ShowMoneyFrame(false);
		end

		self.tokens = altCurrency;

		self:Update();
	end

	function PriceDisplayMixin:Update()
		local numTokens = self.tokens and #self.tokens or 0;
		local button, tokenInfo;

		local totalWidth = 0;
		local buttonWidth;

		if self.useMoneyFrame then
			self.MoneyFrame:SetPoint("LEFT", self, "LEFT", totalWidth, 0);
			totalWidth = totalWidth + self.MoneyFrame:GetWidth();
			if numTokens > 0 then
				totalWidth = totalWidth + TOKEN_FRAME_BUTTON_PADDING;
			end
		end

		for i = 1, #self.tokenButtons do    --re-trigger OnEnter
			self.tokenButtons[i]:Hide();
		end

		local currencyInfoCache = {};

		for i = 1, numTokens do
			tokenInfo = self.tokens[i];
			button = self:AcquireTokenButton(i);
			button:Show();
			if i > 1 then
				totalWidth = totalWidth + TOKEN_FRAME_BUTTON_PADDING;
			end
			button:SetPoint("LEFT", self, "LEFT", totalWidth, 0);
			buttonWidth = self:SetupTokenButton(button, tokenInfo, currencyInfoCache);
			totalWidth = totalWidth + buttonWidth;
		end

		if totalWidth < 0 then
			--On test realm some items don't have a price
			totalWidth = 1;
		end

		self:SetWidth(totalWidth);
	end

	local function CreatePriceDisplay(parent)
		local f = CreateFrame("Frame", nil, parent);

		f:SetHeight(16);
		f:SetWidth(32);
		Mixin(f, PriceDisplayMixin);
		f.tokens = {};
		f.tokenButtons = {};
		f.numberFont = "NumberFontNormal";
		f:SetIncludeBank(true);

		return f
	end
	addon.CreatePriceDisplay = CreatePriceDisplay;
end

do  --Slider
	local SliderFrameMixin = {};

	local TEX_COORDS = {
		Thumb_Nomral = {0, 0.5, 0, 0.25},
		Thumb_Disable = {0.5, 1, 0, 0.25},
		Thumb_Highlight = {0, 0.5, 0.25, 0.5},

		Back_Nomral = {0, 0.25, 0.5, 0.625},
		Back_Disable = {0.25, 0.5, 0.5, 0.625},
		Back_Highlight = {0.5, 0.75, 0.5, 0.625},

		Forward_Nomral = {0, 0.25, 0.625, 0.75},
		Forward_Disable = {0.25, 0.5, 0.625, 0.75},
		Forward_Highlight = {0.5, 0.75, 0.625, 0.75},

		Slider_Left = {0, 0.125, 0.875, 1},
		Slider_Middle = {0.125, 0.375, 0.875, 1},
		Slider_Right = {0.375, 0.5, 0.875, 1},
	};

	local function SetTextureCoord(texture, key)
		texture:SetTexCoord( unpack(TEX_COORDS[key]) );
	end

	local SharedMethods = {
		"GetValue", "SetValue", "SetMinMaxValues",
	};

	for k, v in ipairs(SharedMethods) do
		SliderFrameMixin[v] = function(self, ...)
			return self.Slider[v](self.Slider, ...);
		end;
	end


	local SliderScripts = {};

	function SliderScripts:OnMinMaxChanged(min, max)
		if self.formatMinMaxValueFunc then
			self.formatMinMaxValueFunc(min, max);
		end
	end

	function SliderScripts:OnValueChanged(value, userInput)
		if value ~= self.value then
			self.value = value;
		else
			return
		end

		self.ThumbTexture:SetPoint("CENTER", self.Thumb, "CENTER", 0, 0);

		if self.ValueText then
			if self.formatValueFunc then
				self.ValueText:SetText(self.formatValueFunc(value));
			else
				self.ValueText:SetText(value);
			end
		end

		if userInput then
			if self.onValueChangedFunc then
				self.onValueChangedFunc(value, true);
			end
		end
	end

	function SliderScripts:OnMouseDown()
		if self:IsEnabled() then
			self:LockHighlight();
			self:GetParent().isDraggingThumb = true;
			if self.onMouseDownFunc then
				self.onMouseDownFunc(self);
			end
		else
			self:GetParent().isDraggingThumb = false;
		end
		GameTooltip:Hide();
	end

	function SliderScripts:OnMouseUp()
		self:UnlockHighlight();
		local parent = self:GetParent();
		parent.isDraggingThumb = false;
		if parent:IsFocused() then
			parent:OnEnter();
		end
		if self.onMouseUpFunc then
			self.onMouseUpFunc(self);
		end
	end


	local ValueFormatter = {};

	function ValueFormatter.NoChange(value)
		return value
	end

	function ValueFormatter.Percentage(value)
		return string.format("%.0f%%", value * 100);
	end

	function ValueFormatter.Decimal0(value)
		return string.format("%.0f", value);
	end

	function ValueFormatter.Decimal1(value)
		return string.format("%.1f", value);
	end

	function ValueFormatter.Decimal2(value)
		return string.format("%.2f", value);
	end

	local function BackForwardButton_OnClick(self)
		if self.delta then
			self:GetParent():SetValueByDelta(self.delta, true);
		end
	end

	function SliderFrameMixin:OnLoad()
		for k, v in pairs(SliderScripts) do
			self.Slider:SetScript(k, v);
		end

		self.Back:SetScript("OnClick", BackForwardButton_OnClick);
		self.Forward:SetScript("OnClick", BackForwardButton_OnClick);

		self.Slider.Left:SetTexture(Def.SliderTexture);
		self.Slider.Middle:SetTexture(Def.SliderTexture);
		self.Slider.Right:SetTexture(Def.SliderTexture);
		self.Slider.ThumbTexture:SetTexture(Def.SliderTexture);
		self.Slider.ThumbHighlight:SetTexture(Def.SliderTexture);
		self.Slider.ThumbHighlight:SetBlendMode("ADD");
		self.Slider.ThumbHighlight:SetVertexColor(0.5, 0.5, 0.5);

		SetTextureCoord(self.Slider.Left, "Slider_Left");
		SetTextureCoord(self.Slider.Middle, "Slider_Middle");
		SetTextureCoord(self.Slider.Right, "Slider_Right");
		SetTextureCoord(self.Slider.ThumbTexture, "Thumb_Nomral");
		SetTextureCoord(self.Slider.ThumbHighlight, "Thumb_Highlight");

		self.Back.Texture:SetTexture(Def.SliderTexture);
		self.Back.Highlight:SetTexture(Def.SliderTexture);
		SetTextureCoord(self.Back.Texture, "Back_Nomral");
		SetTextureCoord(self.Back.Highlight, "Back_Highlight");
		self.Back.Highlight:SetBlendMode("ADD");
		self.Back.Highlight:SetVertexColor(0.5, 0.5, 0.5);

		self.Forward.Texture:SetTexture(Def.SliderTexture);
		self.Forward.Highlight:SetTexture(Def.SliderTexture);
		SetTextureCoord(self.Forward.Texture, "Forward_Nomral");
		SetTextureCoord(self.Forward.Highlight, "Forward_Highlight");
		self.Forward.Highlight:SetBlendMode("ADD");
		self.Forward.Highlight:SetVertexColor(0.5, 0.5, 0.5);

		self:SetMinMaxValues(0, 100);
		self:SetValueStep(10);
		self:SetObeyStepOnDrag(true);
		self:SetValue(0);

		self:Enable();

		DisableSharpening(self.Slider.Left);
		DisableSharpening(self.Slider.Middle);
		DisableSharpening(self.Slider.Right);

		self:SetLabelWidth(144);

		local function OnEnter()
			self:OnEnter();
		end

		local function OnLeave()
			self:OnLeave();
		end

		self:SetScript("OnEnter", OnEnter);
		self:SetScript("OnLeave", OnLeave);
		self.Back:SetScript("OnEnter", OnEnter);
		self.Back:SetScript("OnLeave", OnLeave);
		self.Forward:SetScript("OnEnter", OnEnter);
		self.Forward:SetScript("OnLeave", OnLeave);
		self.Slider:SetScript("OnEnter", OnEnter);
		self.Slider:SetScript("OnLeave", OnLeave);

		self:SetFormatValueFunc(nil);
	end

	function SliderFrameMixin:Enable()
		self.Slider:Enable();
		self.Back:Enable();
		self.Forward:Enable();
		SetTextureCoord(self.Slider.ThumbTexture, "Thumb_Nomral");
		SetTextureCoord(self.Back.Texture, "Back_Nomral");
		SetTextureCoord(self.Forward.Texture, "Forward_Nomral");
		self.Label:SetTextColor(1, 1, 1);
		self.RightText:SetTextColor(1, 0.82, 0);
	end

	function SliderFrameMixin:Disable()
		self.Slider:Disable();
		self.Back:Disable();
		self.Forward:Disable();
		self.Slider:UnlockHighlight();
		SetTextureCoord(self.Slider.ThumbTexture, "Thumb_Disable");
		SetTextureCoord(self.Back, "Back_Disable");
		SetTextureCoord(self.Forward.Texture, "Forward_Disable");
		self.Label:SetTextColor(0.5, 0.5, 0.5);
		self.RightText:SetTextColor(0.5, 0.5, 0.5);
	end

	function SliderFrameMixin:SetValueByDelta(delta, userInput)
		local value = self:GetValue();
		self:SetValue(value + delta);

		if userInput then
			if self.onValueChangedFunc then
				self.onValueChangedFunc(self:GetValue());
			end
		end
	end

	function SliderFrameMixin:SetValueStep(valueStep)
		self.Slider:SetValueStep(valueStep);
		self.Back.delta = -valueStep;
		self.Forward.delta = valueStep;
	end

	function SliderFrameMixin:SetObeyStepOnDrag(obey)
		self.Slider:SetObeyStepOnDrag(obey);
		if not obey then
			local min, max = self.GetMinMaxValues();
			local delta = (max - min) * 0.1;
			self.Back.delta = -delta;
			self.Forward.delta = delta;
		end
	end

	function SliderFrameMixin:SetLabel(label)
		self.Label:SetText(label);
	end

	function SliderFrameMixin:SetFormatValueFunc(formatValueFunc)
		if not formatValueFunc then
			formatValueFunc = ValueFormatter.NoChange;
		end
		self.Slider.formatValueFunc = formatValueFunc;
		self.RightText:SetText(formatValueFunc(self:GetValue() or 0));
	end

	function SliderFrameMixin:SetFormatValueMethod(method)
		self:SetFormatValueFunc(ValueFormatter[method]);
	end

	function SliderFrameMixin:SetOnValueChangedFunc(onValueChangedFunc)
		self.Slider.onValueChangedFunc = onValueChangedFunc;
		self.onValueChangedFunc = onValueChangedFunc;
	end

	function SliderFrameMixin:SetOnMouseDownFunc(onMouseDownFunc)
		self.Slider.onMouseDownFunc = onMouseDownFunc;
	end

	function SliderFrameMixin:SetOnMouseUpFunc(onMouseUpFunc)
		self.Slider.onMouseUpFunc = onMouseUpFunc;
	end

	function SliderFrameMixin:SetLabelWidth(width)
		self.Label:SetWidth(width);
		self:SetWidth(242 + width);
		self.Slider:SetPoint("LEFT", self, "LEFT", 28 + width, 0);
	end

	function SliderFrameMixin:OnEnter()
		if self.tooltip and not self:IsDraggingThumb() then
			local f = GameTooltip;
			f:Hide();
			f:SetOwner(self, "ANCHOR_NONE");
			f:SetPoint("BOTTOMLEFT", self.Slider, "TOPLEFT", 0, 4);
			f:SetText(self.Label:GetText(), 1, 1, 1, 1, true);
			f:AddLine(self.tooltip, 1, 0.82, 0, true);
			if self.tooltip2 then
				local tooltip2;
				if type(self.tooltip2) == "function" then
					tooltip2 = self.tooltip2();
				else
					tooltip2 = self.tooltip2;
				end
				if tooltip2 then
					f:AddLine(" ", 1, 0.82, 0, true);
					f:AddLine(tooltip2, 1, 0.82, 0, true);
				end
			end
			f:Show();
		end
		if self.onEnterFunc then
			self.onEnterFunc(self);
		end
	end

	function SliderFrameMixin:OnLeave()
		GameTooltip:Hide();
		if self.onLeaveFunc and not self.isDraggingThumb then
			self.onLeaveFunc(self);
		end
	end

	function SliderFrameMixin:IsDraggingThumb()
		return self.isDraggingThumb
	end

	function SliderFrameMixin:SetEnabled(enabled)
		if enabled then
			self:Enable();
		else
			self:Disable();
		end
	end

	function SliderFrameMixin:IsFocused()
		return self:IsMouseMotionFocus() or self.Slider:IsMouseMotionFocus() or self.Back:IsMouseMotionFocus() or self.Forward:IsMouseMotionFocus()
	end

	local function CreateSlider(parent)
		local f = CreateFrame("Frame", nil, parent, "Redux_LootMinimalSliderWithControllerTemplate");
		Mixin(f, SliderFrameMixin);

		f.Slider.ValueText = f.RightText;
		f.Slider.Back = f.Back;
		f.Slider.Forward = f.Forward;

		f:OnLoad();

		return f
	end
	addon.CreateSlider = CreateSlider;
end

do  --DropdownFrame--
	local DropdownFrameMixin = {};

	function DropdownFrameMixin:SetLabel(label)
		self.Label:SetText(label);
	end

	function DropdownFrameMixin:SetButtonText(text)
		self.Button.Text:SetText(text);
	end

	function DropdownFrameMixin:SetPushed(pushed)
		if pushed then
			self.Textures[3]:SetTexCoord(176/256, 1, 80/256, 160/256);
		else
			self.Textures[3]:SetTexCoord(176/256, 1, 0, 80/256);
		end
	end

	function DropdownFrameMixin:SetLabelWidth(width)
		self.Label:SetWidth(width);
		self.Button:SetPoint("LEFT", self, "LEFT", 14 + width, 0);
	end

	function DropdownFrameMixin:UpdateSelectedText()
		if self.menuData and self.menuData.GetSelectedText then
			self:SetButtonText(self.menuData.GetSelectedText());
		else
			self:SetButtonText(nil);
		end
	end

	function DropdownFrameMixin:UpdateEnabledState()
		local menuData = self.menuData;
		local enabled = menuData and ((not menuData.ShouldEnable) or menuData.ShouldEnable());
		self:SetEnabled(enabled);
	end

	function DropdownFrameMixin:SetMenuData(menuData)
		self.menuData = menuData;
		self.Button.tooltip = menuData.tooltip;
		self:UpdateSelectedText();
		self:UpdateEnabledState();
	end

	function DropdownFrameMixin:IsEnabled()
		return self.enabled
	end

	function DropdownFrameMixin:SetEnabled(enabled)
		if enabled then
			self:Enable();
		else
			self:Disable();
		end
	end

	function DropdownFrameMixin:Enable()
		if self.enabled then return end;
		self.enabled = true;
		self.Button:Enable();
		self.Label:SetTextColor(1, 1, 1);
		self.Button.Text:SetTextColor(1, 1, 1);
		for _, tex in ipairs(self.Textures) do
			tex:SetDesaturated(false);
			tex:SetVertexColor(1, 1, 1);
		end
	end

	function DropdownFrameMixin:Disable()
		if not self.enabled then return end;
		self.enabled = false;
		self.Button:Disable();
		self.Label:SetTextColor(0.5, 0.5, 0.5);
		self.Button.Text:SetTextColor(0.5, 0.5, 0.5);
		for _, tex in ipairs(self.Textures) do
			tex:SetDesaturated(true);
			tex:SetVertexColor(0.5, 0.5, 0.5);
		end
	end

	function DropdownFrameMixin:ToggleMenu()
		local menuInfoGetter = self.menuData and self.menuData.MenuInfoGetter or nil;
		if not menuInfoGetter then return end
        MenuUtil.CreateContextMenu(self.Button, function(_, root)
            for _, option in ipairs(menuInfoGetter().widgets) do
                local choice = root:CreateRadio(option.text, function() return option.selected end, option.onClickFunc)
                if option.tooltip then Redux:SetChoiceTooltip(choice, option.text, option.tooltip) end
            end
        end)
	end

	function DropdownFrameMixin:SetShortened(shortened)
		if shortened then
			self.Label:Hide();
			self:SetWidth(300);
		else
			self.Label:Show();
			self:SetWidth(386);
		end
	end


	local DropdownButtonMixin = {};

	function DropdownButtonMixin:OnEnter()
		if self.Text:IsTruncated() or self.tooltip then
			local tooltip = GameTooltip;
			tooltip:SetOwner(self, "ANCHOR_RIGHT");
			tooltip:SetText(self.Text:GetText(), 1, 1, 1);
			if self.tooltip then
				if type(self.tooltip) == "function" then
					tooltip:AddLine(self.tooltip(), 1, 0.82, 0, true);
				else
					tooltip:AddLine(self.tooltip, 1, 0.82, 0, true);
				end
			end
			tooltip:Show();
		end
	end

	function DropdownButtonMixin:OnLeave()
		GameTooltip:Hide();
	end

	function DropdownButtonMixin:OnMouseDown()
		if self:IsEnabled() then
			self:GetParent():SetPushed(true);
		end
	end

	function DropdownButtonMixin:OnMouseUp()
		self:GetParent():SetPushed(false);
	end

	function DropdownButtonMixin:OnClick()
		self:GetParent():ToggleMenu();
	end


	addon.CreateDropdownFrame = function(parent)
		local f = CreateFrame("Frame", nil, parent);
		Mixin(f, DropdownFrameMixin);
		f:SetSize(342, 24);

		local Label = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightMedium");
		f.Label = Label;
		Label:SetJustifyH("LEFT");
		Label:SetPoint("LEFT", f, "LEFT", 0, 0);

		local Button = CreateFrame("Button", nil, f);
		f.Button = Button;

		f.Textures = API.CreateThreeSliceTextures(Button, "BACKGROUND", 16, 40, 8, Def.DropdownTexture, true);
		f.Textures[1]:SetTexCoord(0, 32/256, 0, 80/256);
		f.Textures[2]:SetTexCoord(32/256, 176/256, 0, 80/256);
		f.Textures[3]:SetTexCoord(176/256, 1, 0, 80/256);
		f.Textures[3]:SetSize(40, 40);

		f.HighlightTextures = API.CreateThreeSliceTextures(Button, "HIGHLIGHT", 16, 40, 8, Def.DropdownTexture, true);
		f.HighlightTextures[1]:SetTexCoord(0, 32/256, 160/256, 240/256);
		f.HighlightTextures[2]:SetTexCoord(32/256, 176/256, 160/256, 240/256);
		f.HighlightTextures[3]:SetTexCoord(176/256, 1, 160/256, 240/256);
		f.HighlightTextures[3]:SetSize(40, 40);

		local a = 0.25;
		for _, tex in ipairs(f.HighlightTextures) do
			tex:SetVertexColor(a, a, a);
			tex:SetBlendMode("ADD");
		end

		Button:SetSize(240, 24);
		Button:SetPoint("RIGHT", f, "RIGHT", -12, 0);

		Button.Text = Button:CreateFontString(nil, "OVERLAY", "GameFontHighlight");
		Button.Text:SetPoint("LEFT", Button, "LEFT", 8, 0);
		Button.Text:SetPoint("RIGHT", Button, "RIGHT", -46, 0);
		Button.Text:SetMaxLines(1);
		Button.Text:SetJustifyH("LEFT");

		Mixin(Button, DropdownButtonMixin);
		Button:SetScript("OnEnter", Button.OnEnter);
		Button:SetScript("OnLeave", Button.OnLeave);
		Button:SetScript("OnClick", Button.OnClick);
		Button:SetScript("OnMouseDown", Button.OnMouseDown);
		Button:SetScript("OnMouseUp", Button.OnMouseUp);
		Button:SetMotionScriptsWhileDisabled(true);

		f:SetShortened(false);
		f:SetLabelWidth(144);
		f:Enable();

		return f
	end
end

do  --UIPanelButton
	local UIPanelButtonMixin = {};

	function UIPanelButtonMixin:OnClick(button)

	end

	function UIPanelButtonMixin:SetButtonState(stateIndex)
		--1 Normal  2 Pushed  3 Disabled
		if stateIndex == 1 then
			self.Background:SetTexCoord(0/512, 128/512, 0, 0.125);
		elseif stateIndex == 2 then
			self.Background:SetTexCoord(132/512, 260/512, 0, 0.125);
		elseif stateIndex == 3 then
			self.Background:SetTexCoord(264/512, 392/512, 0, 0.125);
		end
	end

	function UIPanelButtonMixin:OnMouseDown(button)
		if self:IsEnabled() then
			self:SetButtonState(2);
		end
	end

	function UIPanelButtonMixin:OnMouseUp(button)
		if self:IsEnabled() then
			self:SetButtonState(1);
		end
	end

	function UIPanelButtonMixin:OnDisable()
		self:SetButtonState(3);
	end

	function UIPanelButtonMixin:OnEnable()
		self:SetButtonState(1);
	end

	function UIPanelButtonMixin:OnEnter()

	end

	function UIPanelButtonMixin:OnLeave()

	end

	function UIPanelButtonMixin:SetButtonText(text)
		self:SetText(text);
	end

	local function CreateUIPanelButton(parent)
		local f = CreateFrame("Button", nil, parent);
		f:SetSize(144, 24);
		Mixin(f, UIPanelButtonMixin);

		f:SetScript("OnMouseDown", f.OnMouseDown);
		f:SetScript("OnMouseUp", f.OnMouseUp);
		f:SetScript("OnEnter", f.OnEnter);
		f:SetScript("OnLeave", f.OnLeave);
		f:SetScript("OnEnable", f.OnEnable);
		f:SetScript("OnDisable", f.OnDisable);

		f.Background = f:CreateTexture(nil, "BACKGROUND");
		f.Background:SetTexture("Interface/AddOns/Redux_Loot/Art/Button/UIPanelButton");
		f.Background:SetTextureSliceMargins(32, 16, 32, 16);
		f.Background:SetTextureSliceMode(1);
		f.Background:SetAllPoints(true);
		DisableSharpening(f.Background);

		f.Highlight = f:CreateTexture(nil, "HIGHLIGHT");
		f.Highlight:SetTexture("Interface/AddOns/Redux_Loot/Art/Button/UIPanelButton");
		f.Highlight:SetTextureSliceMargins(32, 16, 32, 16);
		f.Highlight:SetTextureSliceMode(0);
		f.Highlight:SetAllPoints(true);
		f.Highlight:SetBlendMode("ADD");
		f.Highlight:SetVertexColor(0.5, 0.5, 0.5);
		f.Highlight:SetTexCoord(396/512, 1, 0, 0.125);

		f:SetNormalFontObject("GameFontNormal");
		f:SetHighlightFontObject("GameFontHighlight");
		f:SetDisabledFontObject("GameFontDisable");
		f:SetPushedTextOffset(0, -1);

		f:SetButtonState(1);

		return f
	end
	addon.CreateUIPanelButton = CreateUIPanelButton;
end

do  --KeybindButton
	local KeybindListener = CreateFrame("Frame");

	function KeybindListener:SetOwner(keybindButton)
		if keybindButton:IsVisible() then
			self:OnHide();
			self:SetParent(keybindButton);
			self.owner = keybindButton;
			self:SetScript("OnKeyDown", self.OnKeyDown);
			self:Show();
		end
	end

	function KeybindListener:OnHide()
		self:Hide();
		self:SetScript("OnKeyDown", nil);
		if self.owner then
			self.owner:ListenKey(false);
			self.owner = nil;
		end
	end
	KeybindListener:SetScript("OnHide", KeybindListener.OnHide);

	KeybindListener.invalidKeys = {
		ESCAPE = true,
		UNKNOWN = true,
		PRINTSCREEN = true,
	};

	function KeybindListener:OnKeyDown(key, down)
		if self.invalidKeys[key] then
			self:Hide();
			return
		end

		if self.owner then
			self.owner:SetKeyText(key);
			if self.owner.dbKey then
				addon.SetDBValue(self.owner.dbKey, key, true);
			end
		end

		self:Hide();
	end


	local KeybindButtonMixin = {};

	function KeybindButtonMixin:OnClick(button)
		if button == "LeftButton" then
			self.isActive = not self.isActive;
			self:ListenKey(self.isActive);
		else
			self:ListenKey(false);
		end
	end

	function KeybindButtonMixin:ListenKey(state)
		self.isActive = state;
		if state then
			self:SetButtonState(3);
			KeybindListener:SetOwner(self);
		else
			self:SetButtonState(1);
			if KeybindListener.owner == self then
				KeybindListener:Hide();
			end
		end
	end

	function KeybindButtonMixin:SetButtonState(stateIndex)
		--1 Normal  2 Pushed  3 Activated
		if stateIndex == 1 then
			self.Background:SetTexCoord(0/512, 128/512, 68/512, 132/512);
			self.Highlight:SetTexCoord(396/512, 1, 68/512, 132/512);
			self:UnlockHighlight();
			self.Highlight:SetVertexColor(0.5, 0.5, 0.5);
		elseif stateIndex == 2 then
			self.Background:SetTexCoord(132/512, 260/512, 68/512, 132/512);
			self.Highlight:SetTexCoord(396/512, 1, 68/512, 132/512);
			self:UnlockHighlight();
			self.Highlight:SetVertexColor(0.5, 0.5, 0.5);
		elseif stateIndex == 3 then
			self.Background:SetTexCoord(0/512, 128/512, 68/512, 132/512);
			self.Highlight:SetTexCoord(270/512, 386/512, 68/512, 132/512);
			self.Highlight:SetVertexColor(0.8, 0.8, 0.8);
			self:LockHighlight();
		end
	end

	function KeybindButtonMixin:OnMouseDown(button)
		self:SetButtonState(2);
	end

	function KeybindButtonMixin:OnMouseUp(button)
		self:SetButtonState(1);
	end

	function KeybindButtonMixin:OnDisable()

	end

	function KeybindButtonMixin:OnEnable()

	end

	function KeybindButtonMixin:OnEnter()
		if self.tooltip then
			local f = GameTooltip;
			f:Hide();
			f:SetOwner(self, "ANCHOR_RIGHT");
			f:SetText(self.Label:GetText(), 1, 1, 1, 1, true);
			f:AddLine(self.tooltip, 1, 0.82, 0, true);
			f:Show();
		end
	end

	function KeybindButtonMixin:OnLeave()
		GameTooltip:Hide();
	end

	function KeybindButtonMixin:SetLabel(text)
		self.Label:SetText(text);
		self.effectiveWidth = self:GetWidth() + 20 + self.Label:GetWrappedWidth();
	end

	function KeybindButtonMixin:SetKeyText(text)
		if text and type(text) == "string" then
			self:SetText(text);
		else
			text = NOT_BOUND or "Not Bound";
			self:SetText("|cff808080"..text.."|r");
		end
	end

	local function CreateKeybindButton(parent)
		local f = CreateFrame("Button", nil, parent);
		f:SetSize(144, 24);
		Mixin(f, KeybindButtonMixin);

		f:SetScript("OnMouseDown", f.OnMouseDown);
		f:SetScript("OnMouseUp", f.OnMouseUp);
		f:SetScript("OnEnter", f.OnEnter);
		f:SetScript("OnLeave", f.OnLeave);
		f:SetScript("OnEnable", f.OnEnable);
		f:SetScript("OnDisable", f.OnDisable);
		f:SetScript("OnClick", f.OnClick);

		f.Background = f:CreateTexture(nil, "BACKGROUND");
		f.Background:SetTexture("Interface/AddOns/Redux_Loot/Art/Button/UIPanelButton");
		f.Background:SetTextureSliceMargins(32, 16, 32, 16);
		f.Background:SetTextureSliceMode(1);
		f.Background:SetAllPoints(true);
		DisableSharpening(f.Background);

		f.Highlight = f:CreateTexture(nil, "HIGHLIGHT");
		f.Highlight:SetTexture("Interface/AddOns/Redux_Loot/Art/Button/UIPanelButton");
		f.Highlight:SetTextureSliceMargins(32, 16, 32, 16);
		f.Highlight:SetTextureSliceMode(0);
		f.Highlight:SetAllPoints(true);
		f.Highlight:SetBlendMode("ADD");
		f.Highlight:SetVertexColor(0.5, 0.5, 0.5);
		f.Highlight:SetTexCoord(396/512, 1, 68/512, 132/512);

		f:SetNormalFontObject("GameFontHighlight");
		f:SetHighlightFontObject("GameFontHighlight");
		f:SetDisabledFontObject("GameFontDisable");
		f:SetPushedTextOffset(0, -1);

		f.Label = f:CreateFontString(nil, "OVERLAY", "GameFontNormal");
		f.Label:SetJustifyH("RIGHT");
		f.Label:SetJustifyV("MIDDLE");
		f.Label:SetTextColor(1, 0.82, 0);
		f.Label:SetPoint("RIGHT", f, "LEFT", -20, 0);
		f.Label:SetWidth(144);

		f.effectiveWidth = 288;
		f.align = "center";

		f:SetButtonState(1);

		return f
	end
	addon.CreateKeybindButton = CreateKeybindButton;
end

do  --DelayedTooltip
	function DelayedTooltip:OnUpdate(elapsed)
		self.t = self.t + elapsed;
		if self.t > 0.5 then
			self.t = 0;
			self:SetScript("OnUpdate", nil);
			self:ProcessTooltip();
		end
	end

	function DelayedTooltip:ProcessTooltip()
		if self.owner and self.owner:IsVisible() and self.owner:IsMouseMotionFocus() then
			if self.owner.ShowTooltip then
				self.owner.ShowTooltip(self.owner);
			end
		end
		self.owner = nil;
	end

	function DelayedTooltip:OnObjectEnter(owner)
		self.owner = owner;
		self.t = 0;
		self:SetScript("OnUpdate", self.OnUpdate);
	end

	function DelayedTooltip:OnObjectLeave(owner)
		if self.owner == owner then
			self.owner = nil;
		end
	end
end

do  --Esc To Close Frame
	--Add one frame to UISpecialFrames that will handle the closing of other Redux_Loot UIs

	local FramePool = {};

	local CloseDummy = CreateFrame("Frame", "Redux_LootCloseDummyFrame", UIParent);
	CloseDummy:Hide();
	table.insert(UISpecialFrames, CloseDummy:GetName());

	CloseDummy:SetScript("OnHide", function(self)
		self:Hide();
		self:SetScript("OnUpdate", nil);
		for f in pairs(FramePool) do
			f:Hide();
		end
	end);

	function CloseDummy:OnUpdate()
		self:SetScript("OnUpdate", nil);
		for f in pairs(FramePool) do
			if f:IsShown() then
				return
			end
		end
		self:Hide();
	end

	function CloseDummy:Update()
		self:SetScript("OnUpdate", self.OnUpdate);
	end

	function addon.AllowFrameClosingByEsc(frame)
		if not FramePool[frame] then
			FramePool[frame] = true;

			assert(frame:GetScript("OnShow") ~= nil, "This frame does not have an OnShow script.");
			assert(frame:GetScript("OnHide") ~= nil, "This frame does not have an OnHide script.");

			frame:HookScript("OnShow", function()
				CloseDummy:Show();
			end);

			frame:HookScript("OnHide", function()
				CloseDummy:Update()
			end);
		end
	end
end

