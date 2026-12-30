local _, ns = ...
if ns.legacy then return end

local setmetatable, error, format = setmetatable, error, string.format
local strmatch, strfind, gmatch, gsub = string.match, string.find, string.gmatch, string.gsub
local L = ns.L

local Modules = {}
ns.Modules = Modules

local list, byId = {}, {}
Modules.list, Modules.byId = list, byId
Modules.proto = {}
Modules.graphDirty = true

local meta = { __index = Modules.proto }

local corePath = "AddOns\\" .. ns.path
local function source()
	for line in gmatch(debugstack(3, 8, 0), "[^\n]+") do
		if not strfind(line, corePath, 1, true) and not strfind(line, "tail call", 1, true) then
			local file = strmatch(line, "^(.-):%d+:") or line
			return (gsub(file, "^.-AddOns\\", ""))
		end
	end
	return "?"
end

function Modules.New(id, manifest)
	local man = Modules.Normalize(id, manifest)
	local m = byId[id]
	if m then
		local onDuplicate = Modules.onDuplicate
		if onDuplicate then return onDuplicate(m, man) end
		ns.Fault(ns.kernel, format(L["module %s is already registered (%s), duplicate from %s"], id, m._k.file, source()))
		return {}
	end

	local addonId = strmatch(id, "^([^.]+)%.")
	local addon = ns.Addons.byId[addonId]
	if not addon then error(format(L["module %s: call InnKFW:Addon(\"%s\") first"], id, addonId), 3) end

	m = setmetatable({ id = id, active = false, title = man.title }, meta)
	m._k = { man = man, addon = addon, status = "DISABLED", file = source(), attach = true }
	list[#list + 1] = m
	byId[id] = m
	addon.modules[#addon.modules + 1] = m
	Modules.graphDirty = true
	Modules.MarkDirty()
	return m
end

function Modules.NewContext(id, title)
	local m = setmetatable({ id = id, active = false, title = title }, meta)
	m._k = {
		man = {
			requires = {}, optional = {}, uses = {},
			ui = "both", default = false, secure = false, service = false, context = true,
			schema = 1, title = title,
		},
		addon = ns.Addons.byId.InnKFW,
		status = "DISABLED",
		file = ns.path .. "Kernel\\Contexts.lua",
	}
	list[#list + 1] = m
	byId[id] = m
	Modules.graphDirty = true
	Modules.MarkDirty()
	return m
end
