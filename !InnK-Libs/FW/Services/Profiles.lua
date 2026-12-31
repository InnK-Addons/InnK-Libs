local ns = select(2, ...) or InnKFW._ns
if ns.legacy then return end

local type, pairs, tostring, tonumber, format, rawset = type, pairs, tostring, tonumber, string.format, rawset
local gsub, strmatch, floor = string.gsub, string.match, math.floor
local Bus = ns.Bus
local L = ns.L

local MAX_INPUT, MAX_DEPTH = 400000, 8

local function writable(addon, m)
	local saved, target = addon.own.schema[m.id], m._k.man.schema
	return ns.Store.ValidSchema(saved, target) and (saved == nil or saved <= target)
end

local Profiles = ns.Profiles or {}
ns.Profiles = Profiles

local finite = ns.Util.Finite

local function plain(value, depth)
	local tv = type(value)
	if tv == "string" or tv == "boolean" then return value end
	if tv == "number" then return finite(value) and value or nil end
	if tv ~= "table" or depth > MAX_DEPTH then return nil end
	local out = {}
	for k, v in pairs(value) do
		local tk = type(k)
		if tk == "string" or (tk == "number" and finite(k)) then out[k] = plain(v, depth + 1) end
	end
	return out
end

local function sanitize(value, default, depth)
	local tv, td = type(value), type(default)
	if td ~= "table" then
		if tv ~= td or (tv == "number" and not finite(value)) then return nil end
		return value
	end
	if tv ~= "table" or depth > MAX_DEPTH then return nil end
	local any = default["*"]
	if any == nil then any = default["**"] end
	local out = {}
	for k, v in pairs(value) do
		local tk = type(k)
		if tk == "string" or (tk == "number" and finite(k)) then
			local d = default[k]
			if d == nil then d = any end
			-- Тип сверяется там, где есть умолчание. Остальное аддон записал сам: переносим как есть.
			if d ~= nil then out[k] = sanitize(v, d, depth + 1) else out[k] = plain(v, depth + 1) end
		end
	end
	return out
end
Profiles.Sanitize = sanitize

local function merge(dst, src)
	for k, v in pairs(src) do
		if type(v) == "table" then
			if type(dst[k]) ~= "table" then dst[k] = {} end
			merge(dst[k], v)
		else
			dst[k] = v
		end
	end
end

local function slice(addon, m, create)
	local db = addon.db:GetNamespace(m.id, true)
	if not db and create then db = addon.db:RegisterNamespace(m.id, m._k.man.defaults) end
	return db
end

function Profiles.Export(addon)
	local LS, LD = LibStub("LibSerialize"), LibStub("LibDeflate")
	local data = { addon = addon.id, modules = {}, schema = {} }
	for i = 1, #addon.modules do
		local m = addon.modules[i]
		local db = m._k.man.namespace ~= false and writable(addon, m) and slice(addon, m)
		if db then data.modules[m.id], data.schema[m.id] = db.profile, m._k.man.schema end
	end
	local packed = LD:CompressDeflate(LS:Serialize(data))
	local sum = LD:Adler32(packed)
	return format("INNKFW1:%04x%04x:%s", floor(sum / 65536), sum % 65536, LD:EncodeForPrint(packed))
end

function Profiles.Import(addon, text)
	local LS, LD = LibStub("LibSerialize"), LibStub("LibDeflate")
	if type(text) ~= "string" then return nil, L["this is not an InnKFW profile string"] end
	if #text > MAX_INPUT then return nil, L["the string is too long"] end
	text = gsub(text, "%s+", "")
	local sum, body = strmatch(text, "^INNKFW1:(%x%x%x%x%x%x%x%x):(.+)$")
	if not sum then return nil, L["this is not an InnKFW profile string"] end
	local packed = LD:DecodeForPrint(body)
	if not packed or LD:Adler32(packed) ~= tonumber(sum, 16) then return nil, L["the string is damaged or cut off"] end
	local raw = LD:DecompressDeflate(packed)
	if not raw then return nil, L["the string is damaged or cut off"] end
	local ok, data = LS:Deserialize(raw)
	if not ok or type(data) ~= "table" or type(data.modules) ~= "table" then return nil, L["the string is damaged or cut off"] end
	if data.addon ~= addon.id then return nil, format(L["this profile is for %s"], tostring(data.addon)) end

	-- Проверяем все схемы до первого сброса профиля.
	for i = 1, #addon.modules do
		local m = addon.modules[i]
		if m._k.man.namespace ~= false and data.modules[m.id] ~= nil then
			if type(data.modules[m.id]) ~= "table" then return nil, L["the string is damaged or cut off"] end
			local man, from = m._k.man, type(data.schema) == "table" and data.schema[m.id]
			if ns.Store.ValidSchema(from, man.schema) and from and from <= man.schema then
				for v = from + 1, man.schema do
					local step = man.migrate and man.migrate[v]
					if step and not pcall(step, { profile = data.modules[m.id] }, "profile") then from = nil break end
				end
			else
				from = nil
			end
			if not from or not writable(addon, m) then
				return nil, format(L["cannot import profile for incompatible module %s"], m.id)
			end
		end
	end

	local n = 0
	for i = 1, #addon.modules do
		local m = addon.modules[i]
		local incoming = m._k.man.namespace ~= false and data.modules[m.id]
		if type(incoming) == "table" then
			local defaults = m._k.man.defaults
			local clean = sanitize(incoming, defaults and defaults.profile or {}, 0)
			local db = slice(addon, m, true)
			db:ResetProfile(true, true)
			merge(db.profile, clean or {})
			if m.db and m.db._db then rawset(m.db, "profile", nil) end
			n = n + 1
		end
	end
	if n > 0 then Bus.Emit("InnKFW.ProfileChanged", addon.id) end
	return n
end
