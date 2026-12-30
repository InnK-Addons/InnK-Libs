local _, ns = ...
if ns.legacy then return end

local pcall, pairs, wipe, format, tostring = pcall, pairs, wipe, string.format, tostring
local type, getmetatable, setmetatable, sort = type, getmetatable, setmetatable, table.sort
local Log = ns.Log
local L = ns.L

-- У таблиц AceDB с умолчаниями "*" есть собственный __index.
local function copy(t)
	local out = {}
	for k, v in pairs(t) do
		out[k] = type(v) == "table" and copy(v) or v
	end
	return setmetatable(out, getmetatable(t))
end

local function step(fn, slice)
	local changes = {}
	local function draft(source)
		local data = copy(source)
		changes[source] = data
		return data
	end

	local profiles = slice.sv.profiles
	if profiles then
		for _, profile in pairs(profiles) do
			fn({ profile = draft(profile) }, "profile")
		end
	end
	fn({
		char = draft(slice.char), realm = draft(slice.realm),
		class = draft(slice.class), global = draft(slice.global),
	}, "shared")

	-- Применяем всю версию сразу, сохраняя ссылки AceDB на корни разделов.
	for source, data in pairs(changes) do
		wipe(source)
		for k, v in pairs(data) do source[k] = v end
	end
end

local function version(v)
	return type(v) == "number" and ns.Util.Finite(v) and v >= 0 and v % 1 == 0
end

function ns.Store.ValidSchema(saved, target)
	return version(target) and (saved == nil or version(saved))
end

function ns.Store.Migrate(m, slice, own)
	local man = m._k.man
	local target = man.schema
	local saved = own.schema[m.id]
	if not ns.Store.ValidSchema(saved, target) then
		return false, L["schema must be a number"]
	end
	if saved == target then return true end
	if saved == nil then
		own.schema[m.id] = target
		return true
	end
	if saved > target then
		Log.Add(m, "warn", format(L["data is from a newer version (%d > %d), working on a copy"], saved, target))
		return true, nil, true
	end
	if man.migrate then
		local versions = {}
		for v in pairs(man.migrate) do
			if version(v) and v > saved and v <= target then versions[#versions + 1] = v end
		end
		sort(versions)
		for i = 1, #versions do
			local v = versions[i]
			local ok, err = pcall(step, man.migrate[v], slice)
			if not ok then return false, format(L["migration %d: %s"], v, tostring(err)) end
			own.schema[m.id] = v
		end
	end
	own.schema[m.id] = target
	return true
end
