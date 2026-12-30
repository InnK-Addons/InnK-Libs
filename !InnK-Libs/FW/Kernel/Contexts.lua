local _, ns = ...
if ns.legacy then return end

local IsInRaid, IsInGroup = IsInRaid, IsInGroup
local IsInInstance, UnitAffectingCombat = IsInInstance, UnitAffectingCombat
local Modules, Events = ns.Modules, ns.Events
local L = ns.L

local Contexts = {}
ns.Contexts = Contexts

function Contexts.Check(m, event)
	local k = m._k
	local cond = k.eval(event) and true or false
	if cond ~= k.cond then
		k.cond = cond
		Modules.ContextChanged(m)
	end
end

function Contexts.Define(id, title, events, eval)
	local m = Modules.NewContext(id, title)
	local k = m._k
	k.events, k.eval, k.watcher = events, eval, ns.Owner(id)
	k.onEvent = function(event) Contexts.Check(m, event) end
	return m
end

Modules.syncContext = function(m, want)
	local k = m._k
	if want == (k.watching or false) then return end
	k.watching = want
	local events = k.events
	if want then
		k.cond = k.eval() and true or false
		for i = 1, #events do Events.On(k.watcher, events[i], k.onEvent) end
	else
		for i = 1, #events do Events.Off(k.watcher, events[i]) end
	end
end

local GROUP = { "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD" }
local ZONE = { "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD" }

Contexts.Define("@raid", L["in a raid"], GROUP, function()
	return IsInRaid()
end)

Contexts.Define("@party", L["in a party"], GROUP, function()
	return IsInGroup() and not IsInRaid()
end)

Contexts.Define("@group", L["in a group"], GROUP, function()
	return IsInGroup()
end)

Contexts.Define("@instance", L["in a dungeon or raid instance"], ZONE, function()
	local inside, kind = IsInInstance()
	return inside and (kind == "party" or kind == "raid")
end)

Contexts.Define("@pvp", L["on a battleground or arena"], ZONE, function()
	local inside, kind = IsInInstance()
	return inside and (kind == "pvp" or kind == "arena")
end)

Contexts.Define("@combat", L["in combat"], { "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }, function(event)
	if event == "PLAYER_REGEN_DISABLED" then return true end
	if event == "PLAYER_REGEN_ENABLED" then return false end
	return UnitAffectingCombat("player")
end)
