local ns = select(2, ...) or InnKFW._ns
if ns.legacy then return end

local floor, ceil, max, min, format, tonumber, strmatch, type = math.floor, math.ceil, math.max, math.min, string.format, tonumber, string.match, type
local tinsert, tremove = table.insert, table.remove
local GetCursorPosition, IsMouseButtonDown = GetCursorPosition, IsMouseButtonDown
local Scheduler = ns.Scheduler
local L = ns.L

local UI = ns.UI
local Ctor = UI.Ctor
local WHITE = ns.Media.white
local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"

local KEEP, TILE = 8, 8
local CLASSES = { "DEATHKNIGHT", "DRUID", "HUNTER", "MAGE", "MONK", "PALADIN", "PRIEST", "ROGUE", "SHAMAN", "WARLOCK", "WARRIOR" }

local function toRGB(h, s, v)
	local i = floor(h * 6) % 6
	local f = h * 6 - floor(h * 6)
	local p, q, t = v * (1 - s), v * (1 - f * s), v * (1 - (1 - f) * s)
	if i == 0 then return v, t, p end
	if i == 1 then return q, v, p end
	if i == 2 then return p, v, t end
	if i == 3 then return p, q, v end
	if i == 4 then return t, p, v end
	return v, p, q
end

local function toHSV(r, g, b)
	local hi, lo = max(r, g, b), min(r, g, b)
	local d = hi - lo
	local h = 0
	if d > 0 then
		if hi == r then
			h = ((g - b) / d) % 6
		elseif hi == g then
			h = (b - r) / d + 2
		else
			h = (r - g) / d + 4
		end
		h = h / 6
	end
	return h, hi > 0 and d / hi or 0, hi
end

local function toHex(r, g, b)
	return format("%02x%02x%02x", floor(r * 255 + 0.5), floor(g * 255 + 0.5), floor(b * 255 + 0.5))
end

local function fromHex(hex)
	local r, g, b = strmatch(hex or "", "^#?(%x%x)(%x%x)(%x%x)$")
	if not r then return nil end
	return tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255
end

local function layer(f, level, file)
	local t = f:CreateTexture(nil, level)
	t:SetTexture(file or WHITE)
	return t
end

local function checker(f, w, h)
	local tiles = f.tiles or {}
	f.tiles = tiles
	local n = 0
	for y = 0, ceil(h / TILE) - 1 do
		for x = 0, ceil(w / TILE) - 1 do
			n = n + 1
			local t = tiles[n]
			if not t then
				t = layer(f, "BACKGROUND")
				tiles[n] = t
			end
			local c = (x + y) % 2 == 0 and 0.23 or 0.12
			t:SetVertexColor(c, c, c, 1)
			t:ClearAllPoints()
			t:SetPoint("TOPLEFT", x * TILE, -y * TILE)
			t:SetWidth(min(TILE, w - x * TILE))
			t:SetHeight(min(TILE, h - y * TILE))
			t:Show()
		end
	end
	for i = n + 1, #tiles do tiles[i]:Hide() end
end

local function bar(obj)
	local mark = layer(obj, "OVERLAY")
	mark:SetHeight(3)
	obj.mark = mark
end

local function cursor(f)
	local scale = f:GetEffectiveScale()
	local x, y = GetCursorPosition()
	local w, h = f:GetWidth(), f:GetHeight()
	if w <= 0 or h <= 0 then return 0, 0 end
	return max(0, min(1, (x / scale - f:GetLeft()) / w)), max(0, min(1, (f:GetTop() - y / scale) / h))
end

local function follow(f)
	local el = f.el
	if not el or not IsMouseButtonDown("LeftButton") then return f:SetScript("OnUpdate", nil) end
	local x, y = cursor(f)
	el.kind.pick(el, x, y)
end

local function down(el)
	follow(el.frame)
	el.frame:SetScript("OnUpdate", follow)
end

local function reset(el)
	el.frame:SetScript("OnUpdate", nil)
end

UI.Type("colorsv", {
	frame = "Frame",
	pool = "ColorSV2",
	mouse = true,
	down = down,
	reset = reset,
	measure = function() return 196, 150 end,
	created = function(obj)
		obj.hue = layer(obj, "BACKGROUND")
		obj.hue:SetAllPoints()
		local white = layer(obj, "BORDER")
		white:SetAllPoints()
		white:SetGradientAlpha("HORIZONTAL", 1, 1, 1, 1, 1, 1, 1, 0)
		local black = layer(obj, "ARTWORK")
		black:SetAllPoints()
		black:SetGradientAlpha("VERTICAL", 0, 0, 0, 1, 0, 0, 0, 0)
		local mark = CreateFrame("Frame", nil, obj)
		mark:SetWidth(12)
		mark:SetHeight(12)
		local sizes, shades = { 12, 10, 6 }, { 0, 1 }
		for i, level in ipairs({ "BACKGROUND", "BORDER", "ARTWORK" }) do
			local t = layer(mark, level, CIRCLE)
			t:SetWidth(sizes[i])
			t:SetHeight(sizes[i])
			t:SetPoint("CENTER")
			if shades[i] then t:SetVertexColor(shades[i], shades[i], shades[i], 1) else obj.dot = t end
		end
		obj.mark = mark
	end,
	pick = function(el, x, y)
		local st = el.picker
		st.s, st.v = x, 1 - y
		st.update()
	end,
})

UI.Type("colorhue", {
	frame = "Frame",
	pool = "ColorHue2",
	mouse = true,
	down = down,
	reset = reset,
	measure = function() return 16, 150 end,
	created = function(obj)
		local prev
		for i = 0, 5 do
			local t = layer(obj, "ARTWORK")
			if prev then
				t:SetPoint("TOPLEFT", prev, "BOTTOMLEFT")
				t:SetPoint("TOPRIGHT", prev, "BOTTOMRIGHT")
			else
				t:SetPoint("TOPLEFT")
				t:SetPoint("TOPRIGHT")
			end
			local r1, g1, b1 = toRGB(i / 6, 1, 1)
			local r2, g2, b2 = toRGB((i + 1) / 6, 1, 1)
			t:SetGradientAlpha("VERTICAL", r2, g2, b2, 1, r1, g1, b1, 1)
			obj[i + 1] = t
			prev = t
		end
		bar(obj)
	end,
	sized = function(el, w, h)
		for i = 1, 6 do el.frame[i]:SetHeight(h / 6) end
		el.frame.mark:SetWidth(w + 6)
	end,
	pick = function(el, _, y)
		local st = el.picker
		st.h = min(y, 0.9999)
		st.update()
	end,
})

UI.Type("coloralpha", {
	frame = "Frame",
	pool = "ColorAlpha",
	mouse = true,
	down = down,
	reset = reset,
	measure = function() return 16, 150 end,
	created = function(obj)
		obj.fade = layer(obj, "ARTWORK")
		obj.fade:SetAllPoints()
		bar(obj)
	end,
	sized = function(el, w, h)
		checker(el.frame, w, h)
		el.frame.mark:SetWidth(w + 6)
	end,
	pick = function(el, _, y)
		local st = el.picker
		st.a = floor((1 - y) * 100 + 0.5) / 100
		st.update()
	end,
})

UI.Type("colorshow", {
	frame = "Frame",
	pool = "ColorShow",
	mouse = true,
	measure = function() return 60, 38 end,
	created = function(obj)
		obj.was = layer(obj, "ARTWORK")
		obj.was:SetPoint("TOPLEFT")
		obj.was:SetPoint("BOTTOMLEFT")
		obj.now = layer(obj, "ARTWORK")
		obj.now:SetPoint("TOPLEFT", obj.was, "TOPRIGHT")
		obj.now:SetPoint("BOTTOMRIGHT")
	end,
	sized = function(el, w, h)
		checker(el.frame, w, h)
		el.frame.was:SetWidth(w / 2)
	end,
	click = function(el)
		if el.picker and el.frame:GetLeft() and GetCursorPosition() / el.frame:GetEffectiveScale() < el.frame:GetLeft() + el.frame:GetWidth() / 2 then el.picker.restore() end
		return true
	end,
})

local function components()
	local core = UI.sheets.core
	if core.components.InnKFWColorSource then return end
	core:Component("InnKFWColorHead", {
		build = function() return { "row", class = "pickerhead", { "text", id = "t" } } end,
		update = function(el, item) el.refs.t:SetText(item.head) end,
	})
	core:Component("InnKFWColorSource", {
		build = function()
			return { "row", class = "listrow pickersource", { "block", id = "c", class = "pickerdot" }, { "text", id = "n", grow = 1 }, { "text", id = "h", class = "pickerlabel" } }
		end,
		update = function(el, item)
			el.refs.c:SetStyle({ bg = { item.r, item.g, item.b, 1 } })
			el.refs.n:SetText(item.name)
			local a = item.a or 1
			el.refs.h:SetText("#" .. toHex(item.r, item.g, item.b) .. (a < 1 and format(" · %d%%", a * 100 + 0.5) or ""))
		end,
	})
end

local function rgba(c)
	if type(c) == "string" then
		local r, g, b = fromHex(c)
		return r or 1, g or 1, b or 1, 1
	end
	return c[1] or c.r or 1, c[2] or c.g or 1, c[3] or c.b or 1, c[4] or c.a or 1
end

function Ctor:ColorPicker(opts)
	components()
	local ui, owner = self, self.owner
	local recent = UI.module.db.profile.recent
	local old = self.windows and self.windows.colorpicker
	if old then old:Destroy() end
	local hasAlpha = opts.alpha and true or false
	local r0, g0, b0, a0 = rgba(opts.color or { opts.r, opts.g, opts.b, opts.a })
	if not hasAlpha then a0 = 1 end
	local st = { a = a0 }
	st.h, st.s, st.v = toHSV(r0, g0, b0)
	local sources = opts.sources or {}
	local win, minis = nil, 0

	local function report(name, r, g, b, a)
		local h = opts[name]
		if not (h and owner.active) then return end
		if type(h) == "string" then
			Scheduler.call(owner, function() owner[h](owner, r, g, b, a) end)
		else
			Scheduler.call(owner, function() h(r, g, b, a) end)
		end
	end

	local function flash(text)
		local note = win.refs.note
		note:SetText(text)
		ns.Timers.Set(owner, "InnKFW.ColorNote", 1.6, function()
			if note.kind then note:SetText("") end
		end)
	end

	local function field(el, value)
		if not (el.stateSet and el.stateSet.focus) then el:Set("value", value) end
	end

	function st.update(silent)
		local refs = win.refs
		local r, g, b = toRGB(st.h, st.s, st.v)
		local sv, hue = refs.sv.frame, refs.hue.frame
		sv.hue:SetVertexColor(toRGB(st.h, 1, 1))
		sv.mark:ClearAllPoints()
		sv.mark:SetPoint("CENTER", sv, "TOPLEFT", st.s * sv:GetWidth(), -(1 - st.v) * sv:GetHeight())
		sv.dot:SetVertexColor(r, g, b, 1)
		hue.mark:ClearAllPoints()
		hue.mark:SetPoint("CENTER", hue, "TOP", 0, -st.h * hue:GetHeight())
		if refs.alpha then
			local strip = refs.alpha.frame
			strip.fade:SetGradientAlpha("VERTICAL", r, g, b, 0, r, g, b, 1)
			strip.mark:ClearAllPoints()
			strip.mark:SetPoint("CENTER", strip, "TOP", 0, -(1 - st.a) * strip:GetHeight())
		end
		refs.show.frame.now:SetVertexColor(r, g, b, st.a)
		local hex = toHex(r, g, b)
		field(refs.hex, hex)
		field(refs.r, floor(r * 255 + 0.5))
		field(refs.g, floor(g * 255 + 0.5))
		field(refs.b, floor(b * 255 + 0.5))
		field(refs.a, floor(st.a * 100 + 0.5))
		for i = 1, minis do
			local mini = refs["m" .. i]
			mini:SetState("selected", mini.opts.hex == hex)
		end
		if not silent then report("onChange", r, g, b, st.a) end
	end

	local function setColor(r, g, b, a)
		st.h, st.s, st.v = toHSV(r, g, b)
		if a and hasAlpha then st.a = a end
		st.update()
	end

	function st.restore()
		setColor(r0, g0, b0, a0)
		flash(L["Restored"])
	end

	local function channel(i)
		return function(_, v)
			if type(v) ~= "number" then return end
			local c = { toRGB(st.h, st.s, st.v) }
			c[i] = max(0, min(255, v)) / 255
			setColor(c[1], c[2], c[3])
		end
	end

	local right = {
		"column", grow = 1, gap = 5,
		{ "colorshow", id = "show" },
		{ "row", justify = "between", { "text", class = "pickerlabel", text = L["was"] }, { "text", class = "pickerlabel", text = L["now"] } },
		{ "row", gap = 4, { "text", class = "pickerlabel", text = "#" }, { "input", id = "hex", class = "mini", width = 64, maxLetters = 7, set = function(_, text)
			local r, g, b = fromHex(text)
			if r then setColor(r, g, b) end
		end } },
		{ "row", gap = 3,
			{ "text", class = "pickerlabel", text = "R" }, { "input", id = "r", class = "mini", width = 30, numeric = true, maxLetters = 3, set = channel(1) },
			{ "text", class = "pickerlabel", text = "G" }, { "input", id = "g", class = "mini", width = 30, numeric = true, maxLetters = 3, set = channel(2) },
			{ "text", class = "pickerlabel", text = "B" }, { "input", id = "b", class = "mini", width = 30, numeric = true, maxLetters = 3, set = channel(3) } },
		{ "row", gap = 4, { "text", class = "pickerlabel", text = "A" }, { "input", id = "a", class = "mini", width = 36, numeric = true, maxLetters = 3, disabled = not hasAlpha, set = function(_, v)
			if type(v) ~= "number" then return end
			st.a = max(0, min(100, v)) / 100
			st.update()
		end } },
	}
	local top = { "row", gap = 8, align = "start", { "colorsv", id = "sv" }, { "colorhue", id = "hue" } }
	if hasAlpha then top[#top + 1] = { "coloralpha", id = "alpha" } end
	top[#top + 1] = right
	local body = { "column", gap = 6, top, { "block", height = 2 } }

	local function strip(label, colors)
		local row = { "row", gap = 3, { "text", class = "pickerrow", text = label } }
		for i = 1, #colors do
			local c = colors[i]
			local r, g, b, a = rgba(c)
			local hex = toHex(r, g, b)
			minis = minis + 1
			row[#row + 1] = {
				"swatch", id = "m" .. minis, class = "mini", value = { r, g, b, 1 }, hex = hex,
				tooltip = (type(c) == "table" and (c.tip or c.name) or "") .. "  |cff808080#" .. hex .. "|r",
				onClick = function() setColor(r, g, b, a) end,
			}
		end
		body[#body + 1] = row
	end

	local palettes = opts.palettes or {}
	for i = 1, #palettes do strip(palettes[i][1], palettes[i][2]) end
	if opts.classes ~= false and RAID_CLASS_COLORS then
		local classes = {}
		for i = 1, #CLASSES do
			local c = RAID_CLASS_COLORS[CLASSES[i]]
			if c then classes[#classes + 1] = { c.r, c.g, c.b, 1, tip = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[CLASSES[i]] or CLASSES[i] } end
		end
		strip(L["Classes"], classes)
	end
	local last = {}
	for i = 1, min(#recent, KEEP) do last[i] = recent[i] end
	strip(L["Recent"], last)

	local function pickSource(_, item)
		if item.head then return end
		UI.Popup.Close()
		setColor(item.r, item.g, item.b, item.a)
		win.refs.taketext:SetText(item.group .. " > " .. item.name)
		flash(format(L["Taken: %s"], item.name))
	end

	body[#body + 1] = {
		"row", gap = 3, margin = { 4, 0, 0, 0 },
		{ "text", class = "pickerrow", text = L["Take from"] },
		{ "row", id = "take", class = "pickertake", grow = 1, mouse = true,
			onClick = function(el)
				if #sources == 0 then return end
				local data, group = {}, nil
				for i = 1, #sources do
					local s = sources[i]
					if s.group ~= group then
						group = s.group
						data[#data + 1] = { head = group }
					end
					data[#data + 1] = s
				end
				local pop = ui:Build(UIParent, {
					"block", class = "menu", width = el.w,
					{ "list", height = min(#data * 16, 210), rowHeight = 16, data = data, onClick = pickSource,
						row = function(item) return item.head and "InnKFWColorHead" or "InnKFWColorSource" end },
				})
				UI.Popup.Open(pop, el.frame, "top")
			end,
			{ "text", id = "taketext", class = "pickerlabel", grow = 1, text = #sources > 0 and L["a color of another setting..."] or L["no other colors"] },
			{ "icon", icon = "down", size = 9 } },
	}
	body[#body + 1] = {
		"row", gap = 4, margin = { 6, 0, 0, 0 },
		{ "button", class = "mini", text = L["Copy"], onClick = function()
			local r, g, b = toRGB(st.h, st.s, st.v)
			UI.colorClip = { r, g, b, st.a }
			flash(format(L["Copied #%s"], toHex(r, g, b)))
		end },
		{ "button", class = "mini", text = L["Paste"], onClick = function()
			local c = UI.colorClip
			if not c then return flash(L["Copy a color first"]) end
			setColor(c[1], c[2], c[3], c[4])
			flash(L["Pasted"])
		end },
		{ "button", class = "mini", text = L["Reset"], onClick = function()
			local d = opts.default
			if not d then return flash(L["This setting has no default value"]) end
			setColor(rgba(d))
			flash(L["Default color"])
		end },
		{ "block", grow = 1 },
		{ "button", class = "mini", text = L["Cancel"], onClick = function() win:Hide() end },
		{ "button", class = "primary mini", text = L["Done"], onClick = function()
			local r, g, b = toRGB(st.h, st.s, st.v)
			local hex = toHex(r, g, b)
			for i = #recent, 1, -1 do
				if recent[i] == hex then tremove(recent, i) end
			end
			tinsert(recent, 1, hex)
			while #recent > KEEP do recent[#recent] = nil end
			st.done = true
			report("onDone", r, g, b, st.a)
			win:Hide()
		end },
	}
	body[#body + 1] = { "text", id = "note", class = "pickernote", text = "" }

	local title = opts.title or L["Color"]
	if opts.sub then title = title .. "   |cff808080" .. opts.sub .. "|r" end
	win = self:Window("colorpicker", {
		title = title, fit = true, class = "dialog", style = { width = 392 },
		onHide = function()
			UI.Popup.Close()
			if not st.done then
				report("onChange", r0, g0, b0, a0)
				report("onCancel", r0, g0, b0, a0)
			end
			win:Destroy()
		end,
	}, body)
	win:Show()
	local refs = win.refs
	refs.sv.picker, refs.hue.picker, refs.show.picker = st, st, st
	if refs.alpha then refs.alpha.picker = st end
	refs.show.frame.was:SetVertexColor(r0, g0, b0, a0)
	UI.Layout.Flush()
	local anchor = opts.anchor
	local at = anchor and (anchor.frame or anchor)
	if at and at.GetRight and at:GetRight() then
		local f = win.root.frame
		local k = at:GetEffectiveScale() / f:GetEffectiveScale()
		f:ClearAllPoints()
		f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", at:GetRight() * k + 12, at:GetTop() * k)
	end
	st.update(true)
	return win
end
