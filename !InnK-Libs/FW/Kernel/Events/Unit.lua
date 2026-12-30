local _, ns = ...
if ns.legacy then return end

local pcall, pairs, error, format = pcall, pairs, error, string.format
local Signal, Fault = ns.Signal, ns.Fault
local Events = ns.Events
local L = ns.L

local frames = {}
local script

local usig = Signal.New(nil, function(key)
	frames[key]:UnregisterAllEvents()
end)
local ulists = usig.lists
Events.usig = usig

local function onEvent(self, event, unit, ...)
	if not unit then return end
	local list = ulists[self.key]
	if not list then return end
	for i = 1, #list, 2 do
		local o = list[i + 1]
		if o.active then
			local ok, err = pcall(list[i], event, unit, ...)
			if not ok then Fault(o, err) end
		end
	end
end

script = onEvent

local setMain = Events.SetDispatch
function Events.SetDispatch(fire)
	setMain(fire)
	script = fire and function(self, event, unit, ...)
		if unit then return fire(ulists, self.key, event, unit, ...) end
	end or onEvent
	for _, f in pairs(frames) do f:SetScript("OnEvent", script) end
end

function Events.OnUnit(owner, event, u1, u2, h)
	local key = event .. "|" .. u1 .. "|" .. (u2 or "")
	local f = frames[key]
	if not f then
		f = CreateFrame("Frame")
		f.key = key
		f:SetScript("OnEvent", script)
		frames[key] = f
	end
	if not ulists[key] then
		local ok
		if u2 then
			ok = pcall(f.RegisterUnitEvent, f, event, u1, u2)
		else
			ok = pcall(f.RegisterUnitEvent, f, event, u1)
		end
		if not ok then error(format(L["%s is not a unit event"], event), 3) end
	end
	Signal.Add(usig, key, owner, h)
end

function Events.RemoveOwner(owner)
	Signal.RemoveOwner(Events.sig, owner)
	Signal.RemoveOwner(usig, owner)
end

function Events.Count(owner)
	return Signal.Count(Events.sig, owner) + Signal.Count(usig, owner)
end
