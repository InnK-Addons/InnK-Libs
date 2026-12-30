local _, ns = ...
if ns.legacy then return end

local locales = {}
local meta = {
	__index = function(_, k) return k end,
	__newindex = function(t, k, v) rawset(t, k, v == true and k or v) end,
}

function ns.Locale(id)
	local L = locales[id]
	if not L then
		L = setmetatable({}, meta)
		locales[id] = L
	end
	return L
end

ns.L = ns.Locale("InnKFW")
