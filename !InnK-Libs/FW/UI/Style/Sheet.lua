local ns = select(2, ...) or InnKFW._ns
if ns.legacy then return end

local type, pairs, next, error, setmetatable, wipe = type, pairs, next, error, setmetatable, wipe
local sub, format, tinsert = string.sub, string.format, table.insert
local L = ns.L

local UI = ns.UI
local Style = UI.Style
local COLOR, INHERIT = Style.COLOR, Style.INHERIT

UI.sheets = UI.sheets or {}
UI.sheetGen = UI.sheetGen or 0
local sheets = UI.sheets

local Sheet = UI.SheetProto or {}
UI.SheetProto = Sheet
Sheet.__index = Sheet

local RESERVED = { vars = true, extends = true, states = true }
local WEAK = { __mode = "k" }

local function chain(sheet)
	if sheet.chainGen == UI.sheetGen then return sheet.chain end
	local list, seen, s = {}, {}, sheet
	while s and not seen[s] do
		seen[s] = true
		tinsert(list, 1, s)
		local base = s.extends and sheets[s.extends]
		if s.extends and not base then UI.Warn(format(L["sheet %s: no sheet %s to extend"], s.id, s.extends)) end
		s = base or (s.id ~= "core" and sheets.core) or nil
	end
	sheet.chain, sheet.chainGen = list, UI.sheetGen
	return list
end
Style.Chain = chain

local using

local function var(sheet, name, depth)
	if using then using[name] = true end
	local list = chain(sheet)
	for i = #list, 1, -1 do
		local s = list[i]
		local v = s.over[name]
		if v == nil then v = s.vars[name] end
		if v ~= nil then
			if type(v) == "string" and sub(v, 1, 1) == "$" and depth < 8 then return var(sheet, sub(v, 2), depth + 1) end
			return v
		end
	end
	UI.Warn(format(L["sheet %s: no variable %s"], sheet.id, name))
	return nil
end

local function resolve(sheet, k, v)
	if type(v) == "string" and sub(v, 1, 1) == "$" then
		v = var(sheet, sub(v, 2), 0)
		if v == nil then return nil end
	end
	if COLOR[k] and type(v) ~= "boolean" then
		if type(v) == "table" and type(v[1]) == "string" and sub(v[1], 1, 1) == "$" then
			local base = var(sheet, sub(v[1], 2), 0)
			if base == nil then return nil end
			v = { base, v[2] }
		end
		local c = Style.Color(v)
		if not c then UI.Warn(format(L["sheet %s: bad color in %s"], sheet.id, k)) end
		return c
	end
	return v
end

local function merge(sheet, out, props)
	for k, v in pairs(props) do
		local r = resolve(sheet, k, v)
		if r ~= nil then out[k] = r end
	end
end

function Style.Compute(sheet, tname, classes, states, inline, weak, part)
	local out = {}
	local list = chain(sheet)
	local n = #list
	for i = 1, n do
		local layer = list[i].styles[tname]
		if layer then merge(sheet, out, layer.base) end
	end
	if weak then
		local w = {}
		for i = 1, #INHERIT do
			local k = INHERIT[i]
			w[k], out[k] = out[k], nil
		end
		out.weak = w
	end
	if part then
		for i = 1, n do
			local layer = list[i].styles[part]
			if layer then merge(sheet, out, layer.base) end
		end
	end
	for c = 1, #classes do
		local any, name = "." .. classes[c], tname .. "." .. classes[c]
		for i = 1, n do
			local layer = list[i].styles[any]
			if layer then merge(sheet, out, layer.base) end
		end
		for i = 1, n do
			local layer = list[i].styles[name]
			if layer then merge(sheet, out, layer.base) end
		end
	end
	if inline then merge(sheet, out, inline.base) end
	for s = 1, #states do
		local state = states[s]
		for i = 1, n do
			local layer = list[i].styles[tname]
			local props = layer and layer.states[state]
			if props then merge(sheet, out, props) end
		end
		if part then
			for i = 1, n do
				local layer = list[i].styles[part]
				local props = layer and layer.states[state]
				if props then merge(sheet, out, props) end
			end
		end
		for c = 1, #classes do
			local any, name = "." .. classes[c], tname .. "." .. classes[c]
			for i = 1, n do
				local layer = list[i].styles[any]
				local props = layer and layer.states[state]
				if props then merge(sheet, out, props) end
			end
			for i = 1, n do
				local layer = list[i].styles[name]
				local props = layer and layer.states[state]
				if props then merge(sheet, out, props) end
			end
		end
		local props = inline and inline.states[state]
		if props then merge(sheet, out, props) end
	end
	return out
end

function Style.Cached(sheet, key, tname, classes, states, weak, part)
	local cs = sheet.cache[key]
	if not cs then
		local deps = {}
		using = deps
		cs = Style.Compute(sheet, tname, classes, states, nil, weak, part)
		using = nil
		sheet.cache[key], sheet.deps[key] = cs, deps
	end
	return cs
end

function Style.Component(sheet, name)
	local list = chain(sheet)
	for i = #list, 1, -1 do
		local fn = list[i].components[name]
		if fn then return fn end
	end
	return nil
end

local function extends(sheet, base)
	local list = chain(sheet)
	for i = 1, #list do
		if list[i] == base then return true end
	end
	return false
end

function UI.Invalidate(base, names)
	for _, sheet in pairs(sheets) do
		if not base or extends(sheet, base) then
			if names then
				local cache = sheet.cache
				for key, deps in pairs(sheet.deps) do
					for name in pairs(names) do
						if deps[name] then
							cache[key], sheet.deps[key] = nil, nil
							break
						end
					end
				end
			else
				wipe(sheet.cache)
				wipe(sheet.deps)
			end
			sheet.gen = sheet.gen + 1
			for el in pairs(sheet.live) do UI.Refresh(el) end
		end
	end
end

function UI.FlushSheets()
	local pending = UI.pendingSheets
	if not pending or not next(pending) then return end
	UI.pendingSheets = {}
	for sheet, names in pairs(pending) do UI.Invalidate(sheet, names) end
end

function Style.Rank(sheet, state)
	local rank = Style.STATES[state]
	if rank then return rank end
	local list = chain(sheet)
	for i = #list, 1, -1 do
		local order = list[i].order[state]
		if order then return 4 + order / 1000 end
	end
	return 4.9
end

function UI.Sheet(id, def)
	if type(id) ~= "string" or type(def) ~= "table" then error(L["Sheet: an id and a table are expected"], 3) end
	local sheet = sheets[id]
	if sheet and not UI.redeclare then
		ns.Fault(ns.kernel, format(L["style sheet %s is already declared"], id))
		return sheet
	end
	if not sheet then
		sheet = setmetatable({ id = id, live = setmetatable({}, WEAK), cache = {}, deps = {}, components = {}, over = {}, gen = 0 }, Sheet)
		sheets[id] = sheet
	end
	local vars, styles, order = {}, {}, {}
	if def.vars then
		for k, v in pairs(def.vars) do vars[k] = v end
	end
	if def.states then
		for i = 1, #def.states do order[def.states[i]] = i end
	end
	for name, raw in pairs(def) do
		if not RESERVED[name] then
			if type(raw) == "table" then
				local layer = Style.Compile(raw, id .. ":" .. name)
				styles[name] = layer
				for state in pairs(layer.states) do
					if not Style.STATES[state] and not order[state] then
						UI.Warn(format(L["style %s: %s is neither a property nor a declared state"], id .. ":" .. name, state))
					end
				end
			else
				UI.Warn(format(L["sheet %s: style %s must be a table"], id, tostring(name)))
			end
		end
	end
	sheet.vars, sheet.styles, sheet.order, sheet.extends = vars, styles, order, def.extends
	UI.sheetGen = UI.sheetGen + 1
	UI.Invalidate()
	return sheet
end

function Sheet:Set(name, value)
	if self.over[name] == value and type(value) ~= "table" then return end
	self.over[name] = value
	local pending = UI.pendingSheets
	if not pending then
		pending = {}
		UI.pendingSheets = pending
	end
	local names = pending[self]
	if not names then
		names = {}
		pending[self] = names
	end
	names[name] = true
	UI.Wake()
end

function Sheet:Get(name)
	return var(self, name, 0)
end

function Sheet:Component(name, fn)
	local ok = type(fn) == "function" or (type(fn) == "table" and type(fn.build) == "function")
	if type(name) ~= "string" or not ok then error(L["Component: a name and a function are expected"], 2) end
	self.components[name] = fn
end
