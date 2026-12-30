local _, ns = ...
if ns.legacy then return end

local Store = ns.Store
local type = type

local function scope(addon)
	local own = addon.own
	if addon.wanted ~= "char" then return own.wanted end
	local key = UnitName("player") .. " - " .. GetRealmName()
	if type(own.wantedChar) ~= "table" then own.wantedChar = {} end
	local t = own.wantedChar[key]
	if type(t) ~= "table" then
		t = {}
		own.wantedChar[key] = t
	end
	return t
end

function Store.GetWanted(m)
	local k = m._k
	local v = scope(k.addon)[m.id]
	if v == nil then return k.man.default end
	return v
end

function Store.SetWanted(m, on)
	scope(m._k.addon)[m.id] = on and true or false
end
