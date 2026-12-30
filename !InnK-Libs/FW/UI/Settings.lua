local ns = select(2, ...) or InnKFW._ns
if ns.legacy then return end

local type, lower, gsub, find, byte, char = type, string.lower, string.gsub, string.find, string.byte, string.char
local Modules = ns.Modules
local L = ns.L

local UI = ns.UI

local function fold(c)
	local b = byte(c)
	if b == 129 then return "\209\145" end
	if b < 160 then return "\208" .. char(b + 32) end
	return "\209" .. char(b - 32)
end

function UI.Lower(s)
	return (gsub(lower(s), "\208([\129\144-\175])", fold))
end

local sync

local CONTROL = {}

function CONTROL.toggle(s, m, opt)
	return { "toggle",
		get = function() return m.db:Get(opt[2]) end,
		set = function(_, v)
			m.db:Set(opt[2], v and true or false)
			sync(s)
		end }
end

function CONTROL.range(s, m, opt)
	local step = opt.step or 1
	return { "slider", width = opt.width or 180, min = opt.min, max = opt.max, step = step,
		format = opt.format or (step >= 1 and "%d" or step >= 0.1 and "%.1f" or "%.2f"),
		get = function() return m.db:Get(opt[2]) end,
		set = function(_, v)
			m.db:Set(opt[2], v)
			sync(s)
		end }
end

function CONTROL.color(s, m, opt)
	return { "swatch", opacity = opt.alpha ~= false,
		get = function() return m.db:Get(opt[2]) end,
		set = function(_, c)
			m.db:Set(opt[2], c)
			sync(s)
		end }
end

function CONTROL.select(s, m, opt)
	return { "dropdown", width = opt.width or 160, values = opt.values,
		get = function() return m.db:Get(opt[2]) end,
		set = function(_, v)
			m.db:Set(opt[2], v)
			sync(s)
		end }
end

function CONTROL.input(s, m, opt)
	return { "input", width = opt.width or 160, numeric = opt.numeric, maxLetters = opt.maxLetters,
		get = function() return m.db:Get(opt[2]) end,
		set = function(_, v)
			if v == "" and opt.numeric then v = 0 end
			m.db:Set(opt[2], v)
			sync(s)
		end }
end

function CONTROL.button(s, m, opt)
	return { "button", text = opt.text or opt[3],
		onClick = function()
			local fn = opt.func
			if type(fn) == "string" then m[fn](m) elseif fn then fn(m) end
			sync(s)
		end }
end

function sync(el)
	if not el.kind then return end
	local m = el.module
	local db = m.db
	if not db then return end
	local rows = el.rows
	for i = 1, #rows do
		local row = rows[i]
		local c, opt = row.control, row.opt
		c:Refresh()
		local off = opt.disabled
		if type(off) == "function" then off = off(db.profile, m) end
		off = off and true or false
		if row.off ~= off then
			row.off = off
			c:Enable(not off)
			row.label:SetState("disabled", off)
		end
	end
end

local function add(el, parent, m, options)
	local ui, rows = el.ui, el.rows
	for i = 1, #options do
		local opt = options[i]
		local kind = opt[1]
		local make = CONTROL[kind]
		if kind == "group" then
			local group = UI.New(ui, "column", parent)
			UI.New(ui, "text", group, { class = "optiontitle", text = opt[2] })
			local from = #rows + 1
			add(el, UI.New(ui, "column", group, { class = "optionbody" }), m, opt[3])
			el.groups[#el.groups + 1] = { el = group, from = from, to = #rows }
		elseif kind == "text" then
			UI.New(ui, "text", parent, { class = "optionnote", text = opt[2], textWrap = true })
		elseif make then
			local row = UI.New(ui, "row", parent, { class = "optionrow", mouse = true, tooltip = opt.desc })
			row.label = UI.New(ui, "text", row, { class = "optionlabel", grow = 1, text = kind == "button" and not opt.text and "" or opt[3] })
			row.control = UI.Build(ui, row, make(el, m, opt), nil)
			row.opt = opt
			rows[#rows + 1] = row
		else
			UI.Warn(L["settings: unknown option kind"] .. " " .. tostring(kind))
		end
	end
end

local function fill(el)
	local opts = el.opts
	local m = opts.module
	if type(m) == "string" then m = Modules.byId[m] end
	m = m or el.owner
	el.module, el.rows, el.groups = m, {}, {}
	local options = opts.options or m.options
	if not m.db then
		UI.New(el.ui, "text", el, { class = "optionnote", textWrap = true, text = L["Turn the module on once to see its settings"] })
	elseif type(options) == "table" then
		add(el, el, m, options)
		sync(el)
	end
end

local settings = UI.Type("settings", {
	base = "block",
	build = fill,
	refresh = sync,
})

function settings:Rebuild()
	self:Clear()
	fill(self)
end

function settings:Reset()
	local db = self.module.db
	if db then db:Reset() end
	sync(self)
end

function settings:Filter(text)
	text = text and text ~= "" and UI.Lower(text) or nil
	local rows, groups = self.rows, self.groups
	local n = 0
	for i = 1, #rows do
		local row = rows[i]
		row.match = not text or find(UI.Lower(row.label.text or "") .. UI.Lower(row.opt.text or ""), text, 1, true) ~= nil
		if row.match then
			n = n + 1
			row:Show()
		else
			row:Hide()
		end
	end
	for i = 1, #groups do
		local g = groups[i]
		local any = false
		for j = g.from, g.to do
			if rows[j].match then
				any = true
				break
			end
		end
		if any then g.el:Show() else g.el:Hide() end
	end
	return n
end
