--[[-----------------------------------------------------------------------------
ColorPicker Widget
-------------------------------------------------------------------------------]]
local Type, Version = "ColorPicker", 11027
local AceGUI = LibStub and LibStub("AceGUI-3.0", true)
if not AceGUI or (AceGUI:GetWidgetVersion(Type) or 0) >= Version then return end

-- Lua APIs
local pairs = pairs

-- WoW APIs
local CreateFrame, UIParent = CreateFrame, UIParent

-- Global vars/functions that we don't upvalue since they might get hooked, or upgraded
-- List them here for Mikk's FindGlobals script
-- GLOBALS: ShowUIPanel, HideUIPanel, ColorPickerFrame, OpacitySliderFrame

--[[-----------------------------------------------------------------------------
Support functions
-------------------------------------------------------------------------------]]
local function OwnsPicker(self, picker)
	return self.picker == picker and ColorPickerFrame.func == picker.color
		and ColorPickerFrame.opacityFunc == picker.opacity and ColorPickerFrame.cancelFunc == picker.cancel
end

local function ReleasePicker(self)
	local picker = self.picker
	if not picker then return end
	local owned = OwnsPicker(self, picker)
	self.picker = nil
	if ColorPickerFrame.func == picker.color then ColorPickerFrame.func = nil end
	if ColorPickerFrame.opacityFunc == picker.opacity then ColorPickerFrame.opacityFunc = nil end
	if ColorPickerFrame.cancelFunc == picker.cancel then ColorPickerFrame.cancelFunc = nil end
	if owned and ColorPickerFrame:IsShown() then HideUIPanel(ColorPickerFrame) end
end

--[[-----------------------------------------------------------------------------
Scripts
-------------------------------------------------------------------------------]]
local function Control_OnEnter(frame)
	frame.obj:Fire("OnEnter")
end

local function Control_OnLeave(frame)
	frame.obj:Fire("OnLeave")
end

local function ColorSwatch_OnClick(frame)
	local self = frame.obj
	if self.disabled then return end
	HideUIPanel(ColorPickerFrame)
	ColorPickerFrame:SetFrameStrata("FULLSCREEN_DIALOG")
	ColorPickerFrame:SetFrameLevel(frame:GetFrameLevel() + 10)
	ColorPickerFrame:SetClampedToScreen(true)

	local r, g, b, a = self.r, self.g, self.b, self.HasAlpha and self.a or 1
	local picker = {}
	self.picker = picker
	local function Update(cancel)
		if not picker.ready or ColorPickerFrame.noColorCallback or not OwnsPicker(self, picker) then return end
		local red, green, blue, alpha = r, g, b, a
		if not cancel then
			red, green, blue = ColorPickerFrame:GetColorRGB()
			alpha = self.HasAlpha and 1 - OpacitySliderFrame:GetValue() or 1
		end
		local confirmed = cancel or not ColorPickerFrame:IsVisible()
		if confirmed then
			-- A callback can immediately release or reopen this widget.
			ReleasePicker(self)
		elseif red == self.r and green == self.g and blue == self.b and alpha == self.a then
			return
		end
		self:SetColor(red, green, blue, alpha)
		self:Fire(confirmed and "OnValueConfirmed" or "OnValueChanged", red, green, blue, alpha)
	end
	picker.color = function()
		-- OK hides the panel, then calls the color and opacity handlers in order.
		if ColorPickerFrame:IsVisible() then Update(false) end
	end
	picker.opacity = function() Update(false) end
	picker.cancel = function() Update(true) end
	ColorPickerFrame.func = picker.color
	ColorPickerFrame.opacityFunc = picker.opacity
	ColorPickerFrame.cancelFunc = picker.cancel
	ColorPickerFrame.hasOpacity = self.HasAlpha
	ColorPickerFrame.opacity = 1 - a
	ColorPickerFrame:SetColorRGB(r, g, b)
	ShowUIPanel(ColorPickerFrame)
	picker.ready = true
	AceGUI:ClearFocus()
end

--[[-----------------------------------------------------------------------------
Methods
-------------------------------------------------------------------------------]]
local methods = {
	["OnAcquire"] = function(self)
		self:SetHeight(24)
		self:SetWidth(200)
		self:SetHasAlpha(false)
		self:SetColor(0, 0, 0, 1)
		self:SetDisabled(nil)
		self:SetLabel(nil)
	end,

	["OnRelease"] = ReleasePicker,

	["SetLabel"] = function(self, text)
		self.text:SetText(text)
	end,

	["SetColor"] = function(self, r, g, b, a)
		self.r = r
		self.g = g
		self.b = b
		self.a = a or 1
		self.colorSwatch:SetVertexColor(r, g, b, a)
	end,

	["SetHasAlpha"] = function(self, HasAlpha)
		self.HasAlpha = HasAlpha
	end,

	["SetDisabled"] = function(self, disabled)
		self.disabled = disabled
		if self.disabled then
			ReleasePicker(self)
			self.frame:Disable()
			self.text:SetTextColor(0.5, 0.5, 0.5)
		else
			self.frame:Enable()
			self.text:SetTextColor(1, 1, 1)
		end
	end
}

--[[-----------------------------------------------------------------------------
Constructor
-------------------------------------------------------------------------------]]
local function Constructor()
	local frame = CreateFrame("Button", nil, UIParent)
	frame:Hide()

	frame:EnableMouse(true)
	frame:SetScript("OnEnter", Control_OnEnter)
	frame:SetScript("OnLeave", Control_OnLeave)
	frame:SetScript("OnClick", ColorSwatch_OnClick)

	local colorSwatch = frame:CreateTexture(nil, "OVERLAY")
	colorSwatch:SetWidth(19)
	colorSwatch:SetHeight(19)
	colorSwatch:SetTexture("Interface\\ChatFrame\\ChatFrameColorSwatch")
	colorSwatch:SetPoint("LEFT")

	local texture = frame:CreateTexture(nil, "BACKGROUND")
	texture:SetWidth(16)
	texture:SetHeight(16)
	texture:SetTexture(1, 1, 1)
	texture:SetPoint("CENTER", colorSwatch)
	texture:Show()
	colorSwatch.background = texture

	local checkers = frame:CreateTexture(nil, "BACKGROUND")
	checkers:SetWidth(14)
	checkers:SetHeight(14)
	checkers:SetTexture("Tileset\\Generic\\Checkers")
	checkers:SetTexCoord(.25, 0, 0.5, .25)
	checkers:SetDesaturated(true)
	checkers:SetVertexColor(1, 1, 1, 0.75)
	checkers:SetPoint("CENTER", colorSwatch)
	checkers:Show()
	colorSwatch.checkers = checkers

	local text = frame:CreateFontString(nil,"OVERLAY","GameFontHighlight")
	text:SetHeight(24)
	text:SetJustifyH("LEFT")
	text:SetTextColor(1, 1, 1)
	text:SetPoint("LEFT", colorSwatch, "RIGHT", 2, 0)
	text:SetPoint("RIGHT")

	--local highlight = frame:CreateTexture(nil, "HIGHLIGHT")
	--highlight:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
	--highlight:SetBlendMode("ADD")
	--highlight:SetAllPoints(frame)

	local widget = {
		colorSwatch = colorSwatch,
		text        = text,
		frame       = frame,
		type        = Type
	}
	for method, func in pairs(methods) do
		widget[method] = func
	end

	return AceGUI:RegisterAsWidget(widget)
end

AceGUI:RegisterWidgetType(Type, Constructor, Version)
