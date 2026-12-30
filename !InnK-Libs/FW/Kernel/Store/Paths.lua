local _, ns = ...
if ns.legacy then return end

local type, tonumber, strsplit = type, tonumber, strsplit
local Bus = ns.Bus
local methods = ns.Store.methods

-- В пути могут входить динамические идентификаторы строк и объектов.
local LIMIT = 512
local cache, order, cursor = {}, {}, 0

local function parse(path)
	local p = cache[path]
	if not p then
		p = { strsplit(".", path) }
		for i = 1, #p do p[i] = tonumber(p[i]) or p[i] end
		cursor = cursor % LIMIT + 1
		local old = order[cursor]
		if old then cache[old] = nil end
		order[cursor] = path
		cache[path] = p
	end
	return p
end

function methods:Get(path)
	local t = self.profile
	local p = parse(path)
	for i = 1, #p do
		if type(t) ~= "table" then return nil end
		t = t[p[i]]
	end
	return t
end

function methods:Set(path, value)
	local t = self.profile
	local p = parse(path)
	local n = #p
	for i = 1, n - 1 do
		local nxt = t[p[i]]
		if type(nxt) ~= "table" then
			nxt = {}
			t[p[i]] = nxt
		end
		t = nxt
	end
	t[p[n]] = value
	Bus.Emit("InnKFW.ConfigChanged", self._id, path, value)
end
