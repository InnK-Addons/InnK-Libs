local ns = select(2, ...) or InnKFW._ns
if ns.legacy then return end

local type, pairs, setmetatable, tostring, wipe = type, pairs, setmetatable, tostring, wipe
local InCombatLockdown = InCombatLockdown
local gmatch, concat, sort, format = string.gmatch, table.concat, table.sort, string.format
local Scheduler, Modules = ns.Scheduler, ns.Modules
local L = ns.L

local UI = ns.UI
local Style, Layout, Box, Anim = UI.Style, UI.Layout, UI.Box, UI.Anim
local INHERIT, GEO, PLAIN, SHORT = Style.INHERIT, Style.GEO, Style.PLAIN, Style.SHORT

UI.types = UI.types or {}
UI.pool = UI.pool or {}
UI.roots = UI.roots or {}
local types, pool, roots = UI.types, UI.pool, UI.roots

local EMPTY, NONE = {}, {}
function UI.noop() end
local META = { name = true, proto = true, meta = true, dead = true }
local TRANSIT = { "bg", "borderColor", "color" }

local Element = UI.Element or {}
UI.Element = Element
Element.__index = Element

UI.secureOwner = UI.secureOwner or ns.Owner("InnKFW.UI.Secure")

function UI.Locked(el)
	if not InCombatLockdown() then return false end
	while el.parent do el = el.parent end
	return el.secure or false
end

function UI.Uses(m)
	local M = UI.module
	return m == M or (m.active and M.active and m._k.man.uses["InnKFW.UI"]) or false
end

function UI.Type(name, def)
	local kind = types[name]
	if not kind then
		kind = { name = name, proto = {} }
		kind.meta = { __index = kind.proto }
		local proto = kind.proto
		kind.dead = { __index = function(_, k) if type(proto[k]) == "function" then return UI.noop end end }
		types[name] = kind
	end
	local base = def.base and types[def.base]
	setmetatable(kind.proto, { __index = base and base.proto or Element })
	for k in pairs(kind) do
		if not META[k] then kind[k] = nil end
	end
	if base then
		for k, v in pairs(base) do
			if not META[k] then kind[k] = v end
		end
	end
	for k, v in pairs(def) do kind[k] = v end
	if base and base.set and def.set then setmetatable(def.set, { __index = base.set }) end
	return kind.proto
end

local scripts = UI.scripts or {
	OnShow = function(self) return UI.OnShow(self) end,
	OnSizeChanged = function(self, w, h) return UI.OnSize(self, w, h) end,
	OnEnter = function(self) return UI.OnEnter(self) end,
	OnLeave = function(self) return UI.OnLeave(self) end,
	OnMouseDown = function(self, button) return UI.OnMouseDown(self, button) end,
	OnMouseUp = function(self, button) return UI.OnMouseUp(self, button) end,
}
UI.scripts = scripts

UI.frameScripts = UI.frameScripts or {}

local function acquire(kind, host)
	local key = kind.frame
	local list = pool[kind.pool or key]
	local n = list and #list or 0
	local obj
	if n > 0 then
		obj = list[n]
		list[n] = nil
		obj:SetParent(host)
	elseif key == "FontString" then
		obj = host:CreateFontString(nil, "ARTWORK")
	elseif key == "Texture" then
		obj = host:CreateTexture(nil, "ARTWORK")
	else
		obj = CreateFrame(key, nil, host, kind.template)
		if key == "Frame" then
			for name, fn in pairs(scripts) do obj:SetScript(name, fn) end
		else
			obj:SetScript("OnShow", scripts.OnShow)
			obj:SetScript("OnSizeChanged", scripts.OnSizeChanged)
		end
		local extra = UI.frameScripts[key]
		if extra then
			for name, fn in pairs(extra) do obj:SetScript(name, fn) end
		end
		obj:EnableMouse(false)
		if kind.created then kind.created(obj) end
	end
	obj:Show()
	return obj
end

local function rekey(el)
	el.key = (el.part or "") .. "|" .. el.tname .. "|" .. el.classKey .. "|" .. el.stateKey
end

local function inherited(el, cs, k)
	local v = cs[k]
	if v ~= nil then return v end
	local parent = el.parent
	v = parent and parent.inh[k]
	if v ~= nil then return v end
	return cs.weak and cs.weak[k]
end
UI.Inherited = inherited

local function same(a, b)
	if a == b then return true end
	if type(a) ~= "table" or type(b) ~= "table" then return false end
	return a[1] == b[1] and a[2] == b[2] and a[3] == b[3] and (a[4] or 1) == (b[4] or 1)
end

local function equal(a, b)
	local n = 0
	for k, v in pairs(a) do
		n = n + 1
		local w = b[k]
		if v ~= w then
			if k == "weak" then
				if not equal(v, w) then return false end
			elseif not same(v, w) then
				return false
			end
		end
	end
	for _ in pairs(b) do n = n - 1 end
	return n == 0
end

local function inherit(el, cs)
	local up = el.parent and el.parent.inh or NONE
	local inh = up
	for i = 1, #INHERIT do
		if cs[INHERIT[i]] ~= nil then
			inh = {}
			for j = 1, #INHERIT do
				local k = INHERIT[j]
				local v = cs[k]
				if v == nil then v = up[k] end
				inh[k] = v
			end
			break
		end
	end
	local prev = el.inh
	el.inh = inh
	if not prev or prev == inh then return end
	local changed = false
	for i = 1, #INHERIT do
		local k = INHERIT[i]
		if not same(prev[k], inh[k]) then
			changed = true
			break
		end
	end
	local kids = el.children
	if not changed or not kids then return end
	for i = 1, #kids do
		local c = kids[i]
		if c.kind.region then
			c.kind.paint(c, c.cs)
		else
			inherit(c, c.cs)
		end
	end
end

local function paint(el, cs, old, quiet)
	local kind, f = el.kind, el.frame
	local locked = not kind.region and UI.Locked(el)
	if not kind.region then
		Box.Apply(f, cs, el.w, el.h)
		local s = cs.scale or 1
		if el.scale ~= s and not locked then
			el.scale = s
			f:SetScale(s)
		end
		if cs.strata and el.strata ~= cs.strata and not locked then
			el.strata = cs.strata
			f:SetFrameStrata(cs.strata)
		end
		inherit(el, cs)
	end
	local a = cs.alpha or 1
	if el.alpha ~= a and not locked then
		local d = not quiet and old and cs.transition
		if type(d) == "table" then d = d.alpha end
		if d and d > 0 and f:IsVisible() then
			Anim.Start(el, "alpha", el.alpha or 1, a, d, cs.ease)
		else
			Anim.Stop(el, "alpha")
			f:SetAlpha(a)
		end
		el.alpha = a
	end
	if kind.paint then kind.paint(el, cs) end

	local tr = not quiet and old and cs.transition
	if tr and f:IsVisible() then
		for i = 1, #TRANSIT do
			local prop = TRANSIT[i]
			local d = type(tr) == "table" and tr[prop] or tr
			local from, to = old[prop], cs[prop]
			if type(d) == "number" and d > 0 and from and to and not same(from, to) then
				Anim.Start(el, prop, Anim.Current(el, prop) or from, to, d, cs.ease)
			end
		end
	end

	if not old then
		Layout.Dirty(el)
		return
	end
	for k in pairs(GEO) do
		if old[k] ~= cs[k] then
			Layout.Dirty(el)
			return
		end
	end
	if old.offsetX ~= cs.offsetX or old.offsetY ~= cs.offsetY then Layout.Move(el) end
end

function UI.Restyle(el, quiet)
	local sheet, kind = el.sheet, el.kind
	local old = el.cs
	local cs
	if el.inline then
		cs = Style.Compute(sheet, el.tname, el.classes, el.states, el.inline, kind.weak, el.part)
	else
		cs = Style.Cached(sheet, el.key, el.tname, el.classes, el.states, kind.weak, el.part)
	end
	el.gen = sheet.gen
	if cs == old then return end
	el.cs = cs
	if quiet and old and equal(old, cs) then return end
	paint(el, cs, old, quiet)
end

function UI.Refresh(el)
	if el.kind and el.frame:IsVisible() then UI.Restyle(el, true) end
end

local function sync(el)
	if el.gen ~= el.sheet.gen then UI.Restyle(el, true) end
	local kids = el.children
	if kids then
		for i = 1, #kids do sync(kids[i]) end
	end
end
UI.Sync = sync

function UI.OnShow(f)
	local el = f.el
	if not el then return end
	local shown = el.kind.shown
	if shown then shown(el) end
	if el.parent then return end
	sync(el)
	if el.dirty then Layout.Run(el) end
end

function UI.OnSize(f, w, h)
	local el = f.el
	if el and el.external and (el.w ~= w or el.h ~= h) then Layout.Dirty(el) end
end

function UI.Fire(el, name, a)
	local h = el.opts and el.opts[name]
	if not h then return end
	local owner = el.owner
	if owner.active then Scheduler.call(owner, h, el, a) end
end

function UI.Click(el, button)
	local click = el.kind.click
	if click and click(el, button) then return end
	local list = el.list
	if list and list.kind then list.kind.pick(list, el, button) end
	if el.kind then UI.Fire(el, "onClick", button) end
end

function UI.OnEnter(f)
	local el = f.el
	if not el then return end
	el:SetState("hover", true)
	local enter = el.kind.enter
	if enter then enter(el) end
	if el.opts.tooltip then UI.Tip(el) end
	UI.Fire(el, "onEnter")
end

function UI.OnLeave(f)
	local el = f.el
	if not el then return end
	el:SetState("hover", false)
	el:SetState("pressed", false)
	local leave = el.kind.leave
	if leave then leave(el) end
	if el.opts.tooltip then UI.HideTip() end
	UI.Fire(el, "onLeave")
end

local function off(el)
	while el do
		if el.disabled then return true end
		el = el.part and el.parent
	end
	return false
end

function UI.OnMouseDown(f, button)
	local el = f.el
	if not el then return end
	UI.Touch(el)
	if off(el) then return end
	el:SetState("pressed", true)
	local down = el.kind.down
	if down then down(el, button) end
	local list = el.list
	if list and list.kind and list.opts.drag and button == "LeftButton" then list.kind.grab(list, el) end
end

function UI.OnMouseUp(f, button)
	local el = f.el
	if not el then return end
	local was = el.stateSet and el.stateSet.pressed
	el:SetState("pressed", false)
	local up = el.kind.up
	if up and was then up(el, button) end
	if el.dragged then
		el.dragged = nil
		return
	end
	if was and el.kind and not off(el) and f:IsMouseOver() then UI.Click(el, button) end
end

function UI.New(ui, tname, parent, opts, part)
	local kind = types[tname]
	if not kind then
		UI.Warn(format(L["no element type %s"], tostring(tname)))
		kind, tname = types.block, "block"
	end
	if opts and opts.secure and kind.secureKind then kind = types[kind.secureKind] or kind end
	if kind.region and opts and not part and (opts.onClick or opts.mouse or opts.tooltip) then
		local wrap = UI.New(ui, "block", parent, opts)
		wrap.inner = UI.New(ui, tname, wrap, { text = opts.text, icon = opts.icon, texture = opts.texture, size = opts.size, class = opts.class })
		return wrap
	end
	local pel = parent and parent.kind and parent or nil
	if pel and not pel.children then
		UI.Warn(format(L["%s cannot hold children"], pel.tname))
		pel = pel.parent
	end
	local host = pel and (pel.host or pel.frame) or (not (parent and parent.kind) and parent) or UIParent
	if kind.secure then UI.CheckSecure(ui, kind, pel) end
	local obj = acquire(kind, host)
	local sheet = ui.sheet
	opts = opts or EMPTY
	local el = setmetatable({
		frame = obj, kind = kind, tname = tname, ui = ui, sheet = sheet, owner = ui.owner,
		parent = pel, opts = opts, id = opts.id, part = part,
		layout = kind.layout and (opts.layout or kind.layout) or nil,
		children = kind.layout and {} or nil,
		classes = EMPTY, classKey = "", states = EMPTY, stateKey = "",
	}, kind.meta)
	obj.el = el
	sheet.live[el] = true

	if kind.secure and not pel then el.secure = true end
	if pel then
		pel.children[#pel.children + 1] = el
		if part then
			local parts = pel.parts or {}
			pel.parts = parts
			parts[#parts + 1] = el
			el.states, el.stateKey = pel.states, pel.stateKey
		end
	else
		local set = roots[el.owner]
		if not set then
			set = {}
			roots[el.owner] = set
		end
		set[el] = true
	end

	local class = opts.class
	if class and class ~= "" then
		local list = {}
		for c in gmatch(class, "%S+") do list[#list + 1] = c end
		el.classes, el.classKey = list, concat(list, " ")
	end
	local raw
	for k, v in pairs(opts) do
		if PLAIN[k] or SHORT[k] then
			raw = raw or {}
			raw[k] = v
		end
	end
	if opts.style then
		raw = raw or {}
		for k, v in pairs(opts.style) do raw[k] = v end
	end
	if raw then
		el.raw = raw
		el.inline = Style.Compile(raw, tname)
	end
	rekey(el)

	if not kind.region then
		local mouse = kind.mouse or opts.mouse or opts.onClick or opts.onEnter or opts.tooltip
		obj:EnableMouse(mouse and true or false)
	end
	UI.Restyle(el, true)
	if kind.build then kind.build(el, opts) end
	local set = kind.set
	if set then
		for k, v in pairs(opts) do
			local fn = set[k]
			if fn then fn(el, v) end
		end
	end
	if opts.hidden then
		el.hidden = true
		obj:Hide()
	end
	if opts.disabled then el:Enable(false) end
	return el
end

function Element:Set(key, value)
	local set = self.kind.set
	local fn = set and set[key]
	if fn then
		fn(self, value)
	elseif self.inner then
		self.inner:Set(key, value)
	end
end

function Element:Refresh()
	local refresh = self.kind.refresh
	if refresh then refresh(self) end
end

local function spread(el)
	local parts = el.parts
	for i = 1, #parts do
		local p = parts[i]
		if p.kind then
			p.states, p.stateKey = el.states, el.stateKey
			rekey(p)
			UI.Restyle(p)
			if p.parts then spread(p) end
		end
	end
end

function Element:SetText(text)
	self:Set("text", text)
end

function Element:SetClass(class)
	local list = {}
	for c in gmatch(class or "", "%S+") do list[#list + 1] = c end
	local key = concat(list, " ")
	if key == self.classKey then return end
	self.classes, self.classKey = list, key
	rekey(self)
	UI.Restyle(self)
end

function Element:HasClass(class)
	local list = self.classes
	for i = 1, #list do
		if list[i] == class then return true end
	end
	return false
end

function Element:AddClass(class)
	if not self:HasClass(class) then self:SetClass(self.classKey .. " " .. class) end
end

function Element:RemoveClass(class)
	if not self:HasClass(class) then return end
	local list = {}
	for i = 1, #self.classes do
		if self.classes[i] ~= class then list[#list + 1] = self.classes[i] end
	end
	self:SetClass(concat(list, " "))
end

function Element:SetState(name, on)
	on = on and true or nil
	local set = self.stateSet
	if not set then
		if not on then return end
		set = {}
		self.stateSet = set
	end
	if set[name] == on then return end
	set[name] = on
	local list, sheet = {}, self.sheet
	for k in pairs(set) do list[#list + 1] = k end
	if #list > 1 then
		sort(list, function(a, b)
			local ra, rb = Style.Rank(sheet, a), Style.Rank(sheet, b)
			if ra ~= rb then return ra < rb end
			return a < b
		end)
	end
	self.states, self.stateKey = list, concat(list, "+")
	rekey(self)
	UI.Restyle(self)
	if self.parts then spread(self) end
end

function Element:Enable(on)
	self.disabled = not on or nil
	self:SetState("disabled", not on)
	local enable = self.kind.enable
	if enable then enable(self, on) end
end

function Element:SetStyle(raw)
	if raw then
		local mine = self.raw or {}
		for k, v in pairs(raw) do mine[k] = v end
		self.raw = mine
		self.inline = Style.Compile(mine, self.tname)
	else
		self.raw, self.inline = nil, nil
	end
	UI.Restyle(self)
end

-- Видимость, раскладка и атрибуты не должны вытеснять друг друга в очереди.
local function visibility(el)
	if not el.kind then return end
	local method = el.later
	if not method then return end
	el.later = nil
	el[method](el)
end

local function later(el, method)
	el.later = method
	if not el.visibilityKey then el.visibilityKey = {} end
	ns.AfterCombat.Add(UI.secureOwner, el.visibilityKey, function() visibility(el) end)
end

function Element:Show()
	if not self.hidden and not self.later then return end
	if UI.Locked(self) then return later(self, "Show") end
	self.later, self.hidden = nil, nil
	self.frame:Show()
	sync(self)
	Layout.Dirty(self.parent or self)
end

function Element:Hide()
	if self.hidden and not self.later then return end
	if UI.Locked(self) then return later(self, "Hide") end
	self.later, self.hidden = nil, true
	self.frame:Hide()
	if self.parent then Layout.Dirty(self.parent) end
end

function Element:IsShown()
	return not self.hidden
end

function Element:Animate(props, dur, ease, done)
	local f = self.frame
	for prop, to in pairs(props) do
		if prop ~= "loop" then
			local from
			if prop == "alpha" then
				from = f:GetAlpha()
				self.alpha = to
			elseif prop == "offset" then
				from = { self.ox or 0, self.oy or 0 }
			elseif prop == "width" then
				from = self.w or 0
			elseif prop == "height" then
				from = self.h or 0
			else
				from = Anim.Current(self, prop) or self.cs[prop] or UI.WHITE
				to = Style.Color(to) or UI.WHITE
			end
			Anim.Start(self, prop, from, to, dur or 0.2, ease, done, props.loop)
			done = nil
		end
	end
end

function Element:StopAnimation(prop)
	Anim.Stop(self, prop)
end

local function release(el, inner)
	local kind = el.kind
	if not kind then return end
	if not inner and UI.Locked(el) then
		if not el.releaseKey then el.releaseKey = {} end
		ns.AfterCombat.Add(UI.secureOwner, el.releaseKey, function() el:Release() end)
		return
	end
	local kids = el.children
	if kids then
		for i = #kids, 1, -1 do release(kids[i], true) end
	end
	local parent, f = el.parent, el.frame
	if not parent then
		local set = roots[el.owner]
		if set then set[el] = nil end
	elseif not inner then
		local list = parent.children
		for i = 1, #list do
			if list[i] == el then
				table.remove(list, i)
				break
			end
		end
		Layout.Dirty(parent)
	end
	if el.glow then el:StopGlow() end
	local held = el.held
	if held and held:GetParent() == (el.host or f) then
		held:Hide()
		held:ClearAllPoints()
		held:SetParent(ns.parking)
	end
	Anim.Stop(el)
	el.sheet.live[el] = nil
	if kind.reset then kind.reset(el) end
	if not kind.region then
		Box.Reset(f)
		f:EnableMouse(false)
		f:SetScale(1)
		f:UnregisterAllEvents()
		f:SetScript("OnUpdate", nil)
		f:SetScript("OnEvent", nil)
	end
	f:SetAlpha(1)
	f:Hide()
	f:ClearAllPoints()
	f:SetParent(ns.parking)
	f.el = nil
	local key = kind.pool or kind.frame
	local list = pool[key]
	if not list then
		list = {}
		pool[key] = list
	end
	list[#list + 1] = f
	wipe(el)
	setmetatable(el, kind.dead)
end

local function noop() end
UI.dead = UI.dead or {}
UI.dead.__index = function(_, k)
	if type(Element[k]) == "function" then return noop end
	return nil
end

function Element:Release()
	release(self)
end

function Element:Hold(frame)
	if self.kind.region then return end
	local host = self.host or self.frame
	self.held = frame
	frame:SetParent(host)
	frame:ClearAllPoints()
	frame:SetAllPoints(host)
	frame:Show()
end

function Element:Clear()
	local kids = self.children
	if not kids then return end
	if UI.Locked(self) then
		if not self.clearKey then self.clearKey = {} end
		ns.AfterCombat.Add(UI.secureOwner, self.clearKey, function()
			if self.kind then self:Clear() end
		end)
		return
	end
	for i = #kids, 1, -1 do
		release(kids[i], true)
		kids[i] = nil
	end
	Layout.Dirty(self)
end

function UI.ReleaseOwner(owner)
	local set = roots[owner]
	if not set then return end
	for el in pairs(set) do release(el) end
	roots[owner] = nil
	UI.Popup.Prune()
	UI.Win.Prune()
	if UI.ctors then UI.ctors[owner] = nil end
end

function UI.CountOwner(owner)
	local set = roots[owner]
	local n = 0
	if set then
		for _ in pairs(set) do n = n + 1 end
	end
	return n
end

if not UI.released then
	UI.released = true
	Modules.AddReleaser("ui", function(o) return UI.ReleaseOwner(o) end, function(o) return UI.CountOwner(o) end)
end
