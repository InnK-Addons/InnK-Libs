local ns = select(2, ...) or InnKFW._ns
if ns.legacy then return end

local tostring, tonumber, floor, max, min, format = tostring, tonumber, math.floor, math.max, math.min, string.format
local GetCursorPosition, IsMouseButtonDown = GetCursorPosition, IsMouseButtonDown
local STANDARD_TEXT_FONT = STANDARD_TEXT_FONT
local Scheduler = ns.Scheduler

local UI = ns.UI
local Layout = UI.Layout
local inherited = UI.Inherited

local function hook(name)
	return function(self, arg)
		local el = self.el
		if el then el.kind[name](el, arg) end
	end
end

local function adorn(host, text)
	local hint, clear = host.hint, host.clear
	if hint then
		if text == "" then hint:Show() else hint:Hide() end
	end
	if clear then
		if text == "" then clear:Hide() else clear:Show() end
	end
end

local function reveal(el)
	local area, cy = el.parent, el.cy
	if not (cy and area.kind and area.kind.scrolled) then return end
	local view, offset = area.h or 0, area.offset or 0
	if cy < offset then
		area.offset = cy
	elseif cy + (el.ch or 0) > offset + view then
		area.offset = cy + (el.ch or 0) - view
	else
		return
	end
	area.kind.scrolled(area)
end

UI.frameScripts.EditBox = {
	OnCursorChanged = function(self, _, y, _, h)
		local el = self.el
		if not (el and el.multi) then return end
		el.cy, el.ch = -y, h
		reveal(el)
	end,
	OnTextChanged = hook("changed"),
	OnEnterPressed = hook("enterKey"),
	OnEscapePressed = hook("escape"),
	OnEditFocusGained = hook("focused"),
	OnEditFocusLost = hook("blurred"),
	OnTabPressed = hook("tabKey"),
}

local function setText(host, text)
	local edit = host.edit
	host.saved = text
	edit.frame:SetText(text)
	edit.frame:SetCursorPosition(0)
	adorn(host, text)
end

local function commit(host)
	local text = host.edit.frame:GetText() or ""
	if text == host.saved then return end
	local value = text
	if host.opts.numeric and text ~= "" then
		value = tonumber(text)
		if not value then return setText(host, host.saved or "") end
	end
	host.saved, host.value = text, value
	local set = host.opts.set
	if set and host.owner.active then Scheduler.call(host.owner, set, host, value) end
end

UI.Type("editbox", {
	frame = "EditBox",
	layout = "stack",
	mouse = true,
	created = function(obj)
		obj:SetAutoFocus(false)
	end,
	measure = function(el, aw)
		local size = el.fsize or 12
		if not el.multi then return 0, size + 4 end
		local f = el.frame
		local meter = f.meter
		if not meter then
			meter = f:CreateFontString(nil, "ARTWORK")
			meter:SetAlpha(0)
			meter:SetJustifyH("LEFT")
			f.meter = meter
		end
		meter:SetFont(el.face or STANDARD_TEXT_FONT, size, el.flags or "")
		meter:SetWidth(max(1, aw or 0))
		meter:SetText((f:GetText() or "") .. ".")
		return 0, max(meter:GetStringHeight(), size) + 4
	end,
	sized = function(el)
		if el.multi then reveal(el) end
	end,
	paint = function(el, cs)
		local e = el.frame
		local face = UI.Media("font", inherited(el, cs, "fontFace") or STANDARD_TEXT_FONT)
		local size = inherited(el, cs, "fontSize") or 12
		local flags = inherited(el, cs, "fontFlags") or ""
		if el.face ~= face or el.fsize ~= size or el.flags ~= flags then
			el.face, el.fsize, el.flags = face, size, flags
			if not e:SetFont(face, size, flags) then e:SetFont(STANDARD_TEXT_FONT, size, flags) end
			Layout.Dirty(el)
		end
		local c = inherited(el, cs, "color") or UI.WHITE
		e:SetTextColor(c[1], c[2], c[3], c[4] or 1)
	end,
	changed = function(el, user)
		local host = el.input
		local text = el.frame:GetText() or ""
		adorn(host, text)
		if el.multi then Layout.Dirty(el) end
		if user then UI.Fire(host, "onChange", text) end
	end,
	enterKey = function(el)
		if el.multi then return el.frame:Insert("\n") end
		local host = el.input
		commit(host)
		UI.Fire(host, "onEnter", el.frame:GetText() or "")
		el.frame:ClearFocus()
		local root = host
		while root.parent do root = root.parent end
		if root.primary then root.primary() end
	end,
	escape = function(el)
		setText(el.input, el.input.saved or "")
		el.frame:ClearFocus()
	end,
	focused = function(el)
		el.input:SetState("focus", true)
		UI.Touch(el)
	end,
	blurred = function(el)
		local host = el.input
		if not (host and host.kind) then return end
		host:SetState("focus", false)
		commit(host)
	end,
	tabKey = function(el)
		UI.Fire(el.input, "onTab")
	end,
	shown = function(el)
		local host = el.input
		if host and host.saved then setText(host, host.saved) end
	end,
	reset = function(el)
		local f = el.frame
		f:ClearFocus()
		f:SetText("")
		f:EnableMouse(true)
		if el.multi then f:SetMultiLine(false) end
	end,
	set = {
		multiline = function(el, on)
			el.multi = on and true or nil
			el.frame:SetMultiLine(on and true or false)
		end,
	},
})

local input = UI.Type("input", {
	base = "block",
	layout = "row",
	mouse = true,
	build = function(el, opts)
		local multi = opts.multiline and true or nil
		local host = el
		if multi then
			host = UI.New(el.ui, "scroll", el, { grow = 1, alignSelf = "stretch" }, "input/area")
		elseif opts.icon then
			UI.New(el.ui, "icon", el, { icon = opts.icon, size = 12 }, "input/icon")
		end
		local edit = UI.New(el.ui, "editbox", host, { grow = 1, multiline = multi }, "input/edit")
		el.edit, edit.input = edit, el
		edit.frame:SetMaxLetters(opts.maxLetters or (multi and 0 or 120))
		if opts.placeholder then el.hint = UI.New(el.ui, "text", edit, { text = opts.placeholder }, "input/hint") end
		if opts.clear then
			el.clear = UI.New(el.ui, "icon", el, {
				icon = "close", size = 9, hidden = true,
				onClick = function()
					if not el.kind then return end
					setText(el, "")
					el.saved = nil
					commit(el)
				end,
			})
		end
		el.kind.refresh(el)
	end,
	refresh = function(el)
		local v = UI.Read(el)
		setText(el, v == nil and "" or tostring(v))
	end,
	click = function(el)
		el.edit.frame:SetFocus()
		return false
	end,
	enable = function(el, on)
		local f = el.edit.frame
		f:EnableMouse(on and true or false)
		if not on then f:ClearFocus() end
	end,
	set = {
		value = function(el, v)
			el.value = v
			el.kind.refresh(el)
		end,
	},
})

function input:GetText()
	return self.edit.frame:GetText() or ""
end

function input:Focus()
	self.edit.frame:SetFocus()
end

local function shown(el, v)
	local fmt = el.opts.format
	if type(fmt) == "function" then return fmt(v) end
	return fmt and format(fmt, v) or tostring(v)
end

local function bound(el, v)
	local opts = el.opts
	local lo, hi, step = opts.min, opts.max, opts.step
	v = tonumber(v) or lo or 0
	if step and step > 0 then v = tonumber(format("%.6f", floor(v / step + 0.5) * step)) end
	if lo and v < lo then v = lo end
	if hi and v > hi then v = hi end
	return v
end

UI.Type("stepper", {
	base = "block",
	layout = "row",
	build = function(el, opts)
		local function step(d)
			return function()
				if not el.kind then return end
				UI.Write(el, bound(el, (tonumber(UI.Read(el)) or 0) + d * (opts.step or 1)))
				el:Refresh()
			end
		end
		UI.New(el.ui, "button", el, { text = "-", onClick = step(-1) }, "stepper/button")
		el.label = UI.New(el.ui, "text", el, nil, "stepper/value")
		UI.New(el.ui, "button", el, { text = "+", onClick = step(1) }, "stepper/button")
		el.kind.refresh(el)
	end,
	refresh = function(el)
		el.label:Set("text", shown(el, bound(el, UI.Read(el))))
	end,
	set = {
		value = function(el, v)
			el.value = v
			el.kind.refresh(el)
		end,
	},
})

local function fit(bar)
	local host, w = bar.parent, bar.w
	if not w or w <= 0 then return end
	local opts = host.opts
	local lo, hi = opts.min or 0, opts.max or 1
	local p = hi > lo and max(0, min(1, ((host.value or lo) - lo) / (hi - lo))) or 0
	local fill, thumb = bar.fill, bar.thumb
	local fw, ox = max(0.01, p * w), p * (w - (thumb.cs.width or 0))
	if fill.fw ~= fw then
		fill.fw = fw
		Layout.Dirty(fill)
	end
	if thumb.ox ~= ox then
		thumb.ox = ox
		Layout.Dirty(thumb)
	end
end

local function follow(f)
	local bar = f.el
	if not bar then return f:SetScript("OnUpdate", nil) end
	local host = bar.parent
	if not IsMouseButtonDown("LeftButton") then
		f:SetScript("OnUpdate", nil)
		if host.kind then UI.Write(host, host.value) end
		return
	end
	local opts = host.opts
	local lo, hi = opts.min or 0, opts.max or 1
	local x = GetCursorPosition() / f:GetEffectiveScale() - (f:GetLeft() or 0)
	local v = bound(host, lo + (hi - lo) * max(0, min(1, x / (bar.w or 1))))
	if v == host.value then return end
	host.value = v
	if host.label then host.label:Set("text", shown(host, v)) end
	fit(bar)
	if opts.live then UI.Write(host, v) end
end

UI.Type("sliderbar", {
	base = "block",
	layout = "stack",
	mouse = true,
	down = function(el)
		follow(el.frame)
		el.frame:SetScript("OnUpdate", follow)
	end,
	sized = function(el)
		fit(el)
	end,
	reset = function(el)
		el.frame:SetScript("OnUpdate", nil)
	end,
})

UI.Type("slider", {
	base = "block",
	layout = "row",
	build = function(el, opts)
		local bar = UI.New(el.ui, "sliderbar", el, { grow = 1 }, "slider/bar")
		bar.track = UI.New(el.ui, "block", bar, nil, "slider/track")
		bar.fill = UI.New(el.ui, "block", bar, nil, "slider/fill")
		bar.thumb = UI.New(el.ui, "block", bar, nil, "slider/thumb")
		el.bar = bar
		if opts.showValue ~= false then el.label = UI.New(el.ui, "text", el, nil, "slider/value") end
		el.kind.refresh(el)
	end,
	refresh = function(el)
		local v = bound(el, UI.Read(el))
		el.value = v
		if el.label then el.label:Set("text", shown(el, v)) end
		fit(el.bar)
	end,
	set = {
		value = function(el, v)
			el.value = v
			el.kind.refresh(el)
		end,
	},
})
