local _, ns = ...
if ns.legacy then return end

local type, rawset, setmetatable, getmetatable = type, rawset, setmetatable, getmetatable
local AceDB = LibStub("AceDB-3.0")
local Util, Bus = ns.Util, ns.Bus

local SECTIONS = { "profile", "char", "realm", "class", "global" }
local IS_SECTION = {}
for i = 1, #SECTIONS do IS_SECTION[SECTIONS[i]] = true end

local Store = {}
ns.Store = Store

local methods = {}
Store.methods = methods

local facade = {
	__index = function(t, k)
		if IS_SECTION[k] then
			local v = (t._db or t._preview)[k]
			rawset(t, k, v)
			return v
		end
		return methods[k]
	end,
}

function Store.Open(addon, temp)
	local db = AceDB:New(temp or addon.sv or {}, nil, addon.profile == "shared" and true or nil)
	local own = db.sv._innkfw
	if type(own) ~= "table" then
		own = {}
		db.sv._innkfw = own
	end
	if type(own.schema) ~= "table" then own.schema = {} end
	if type(own.wanted) ~= "table" then own.wanted = {} end
	addon.db, addon.own = db, own

	local function changed()
		local modules = addon.modules
		for i = 1, #modules do
			local m = modules[i]
			local slice = m._k.man.namespace ~= false and m.db
			if slice then
				if slice._preview then slice._preview:SetProfile(db:GetCurrentProfile()) end
				rawset(slice, "profile", nil)
			end
		end
		Bus.Emit("InnKFW.ProfileChanged", addon.id)
	end
	db.RegisterCallback(addon, "OnDatabaseReset", function()
		db.sv._innkfw = own
		for i = 1, #addon.modules do
			local m = addon.modules[i]
			if m._k.man.namespace ~= false then
				own.schema[m.id] = m._k.man.schema
				if m.db then
					for j = 1, #SECTIONS do rawset(m.db, SECTIONS[j], nil) end
					if m.db._preview then Store.Attach(m) end
				end
			end
			if m._k.status == "ENABLED" then ns.Modules.Restart(m.id) end
		end
	end)
	db.RegisterCallback(addon, "OnProfileChanged", changed)
	db.RegisterCallback(addon, "OnProfileCopied", changed)
	db.RegisterCallback(addon, "OnProfileReset", changed)
end

function Store.Attach(m)
	local k = m._k
	local addon, man = k.addon, k.man
	if man.namespace == false then
		if getmetatable(m.db) == facade then m.db = nil end
		return true
	end
	local saved = addon.own.schema[m.id]
	if not Store.ValidSchema(saved, man.schema) then return false, ns.L["schema must be a number"] end
	local slice
	if saved and saved > man.schema then
		-- Даже чтение раздела AceDB подставляет умолчания в SV. Открываем только копию.
		slice = m.db and m.db._preview
		if slice then
			slice:RegisterDefaults(man.defaults)
		else
			local records = addon.db.sv.namespaces
			local data = records and records[m.id]
			local copy = type(data) == "table" and Util.Copy(data) or {}
			copy.profileKeys = nil
			slice = AceDB:New(copy, man.defaults, addon.db:GetCurrentProfile())
		end
	else
		slice = addon.db:GetNamespace(m.id, true)
		if slice then
			slice:RegisterDefaults(man.defaults)
		else
			slice = addon.db:RegisterNamespace(m.id, man.defaults)
		end
	end

	local ok, err, newer = Store.Migrate(m, slice, addon.own)
	if not ok then return false, err end

	local db = { _id = m.id }
	if newer then db._preview = slice else db._db = slice end
	m.db = setmetatable(db, facade)
	return true
end

function methods:Reset()
	local slice = self._db or self._preview
	slice:ResetProfile(true, true)
	Bus.Emit("InnKFW.ConfigChanged", self._id)
end

function Store.ResetAll(addon)
	-- AceDB сначала сообщает OnDatabaseReset, затем один OnProfileChanged.
	addon.db:ResetDB(addon.profile == "shared" and "Default" or nil)
end
