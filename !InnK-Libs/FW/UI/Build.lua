local ns = select(2, ...) or InnKFW._ns
if ns.legacy then return end

local type, pairs, error, setmetatable = type, pairs, error, setmetatable
local lower, sub, strfind, max = string.lower, string.sub, string.find, math.max
local Modules = ns.Modules
local L = ns.L

local UI = ns.UI
local Style, Layout = UI.Style, UI.Layout
local Element = UI.Element

UI.ctors = UI.ctors or setmetatable({}, { __mode = "k" })

local Ctor = UI.Ctor or {}
UI.Ctor = Ctor

UI.ctorMeta = UI.ctorMeta or {}
UI.ctorMeta.__index = function(_, k)
	local v = Ctor[k]
	if v ~= nil or type(k) ~= "string" or not strfind(k, "^%u") then return v end
	local tname = lower(sub(k, 1, 1)) .. sub(k, 2)
	v = function(self, parent, opts)
		return self:New(UI.types[tname] and tname or k, parent, opts)
	end
	Ctor[k] = v
	return v
end

local build

local function compose(ui, name, comp, parent, props)
	local fn = type(comp) == "table" and comp.build or comp
	local refs = {}
	local el = build(ui, parent, fn(props, ui), refs)
	el.refs, el.component, el.update = refs, name, type(comp) == "table" and comp.update or nil
	return el
end

function build(ui, parent, spec, refs)
	local tname = spec[1]
	local comp = Style.Component(ui.sheet, tname)
	local el
	if comp then
		el = compose(ui, tname, comp, parent, spec)
	else
		el = UI.New(ui, tname, parent, spec)
		for i = 2, #spec do
			local child = spec[i]
			if child then build(ui, el, child, refs) end
		end
	end
	local id = spec.id
	if id and refs then refs[id] = el end
	return el
end
UI.Build = build

function Ctor:Build(parent, spec)
	local refs = {}
	local el = build(self, parent, spec, refs)
	if el.refs then
		for id, child in pairs(refs) do el.refs[id] = el.refs[id] or child end
	else
		el.refs = refs
	end
	return el
end

function Ctor:Adopt(frame, spec)
	local el = self:Build(frame, spec)
	local a = el.cs.anchor
	if not (a and type(a[2]) == "table") then el:SetStyle({ cover = 0 }) end
	if spec.under then el.frame:SetFrameLevel(max(0, frame:GetFrameLevel() - 1)) end
	return el
end

function Ctor:New(tname, parent, opts)
	local comp = Style.Component(self.sheet, tname)
	if comp then return compose(self, tname, comp, parent, opts or {}) end
	local el = UI.New(self, tname, parent, opts)
	if opts then
		for i = 1, #opts do
			local child = opts[i]
			if child then build(self, el, child, nil) end
		end
	end
	return el
end

function Element:Add(spec)
	if not self.children then return nil end
	local holder = self
	while holder and not holder.refs do holder = holder.parent end
	local el = build(self.ui, self, spec, holder and holder.refs)
	Layout.Dirty(self)
	return el
end

function Element:Update(props)
	local update = self.update
	if update then update(self, props) end
end

function Modules.proto:UI(sheetId)
	if not UI.Uses(self) then error(L["InnKFW.UI must be listed in requires"], 2) end
	local id = sheetId or self._k.addon.id
	local cache = UI.ctors[self]
	if not cache then
		cache = {}
		UI.ctors[self] = cache
	end
	local ui = cache[id]
	local sheet = UI.sheets[id] or UI.sheets.core
	if not ui or ui.sheet ~= sheet then
		ui = setmetatable({ owner = self, sheet = sheet }, UI.ctorMeta)
		cache[id] = ui
	end
	return ui
end
