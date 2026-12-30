local _, ns = ...
if ns.legacy then return end

local format = string.format
local Events = ns.Events
local frame = Events.frame
local L = ns.L

local custom = {}
Events.custom = custom

function Events.register(event)
	frame:RegisterEvent(event)
	if frame:IsEventRegistered(event) then return end
	if not frame.RegisterCustomEvent then
		ns.Log.Add(nil, "warn", format(L["%s is not a game event"], event))
		return
	end
	frame:RegisterCustomEvent(event)
	custom[event] = true
	ns.Log.Add(nil, "info", format(L["%s is not a native event, registered as custom (or it is a typo)"], event))
end

function Events.unregister(event)
	if custom[event] then
		custom[event] = nil
		frame:UnregisterCustomEvent(event)
	else
		frame:UnregisterEvent(event)
	end
end
