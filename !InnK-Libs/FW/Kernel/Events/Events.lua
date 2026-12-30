local _, ns = ...
if ns.legacy then return end

local pcall = pcall
local Signal, Fault = ns.Signal, ns.Fault

local Events = {}
ns.Events = Events

local frame = CreateFrame("Frame")
Events.frame = frame

function Events.register(event)
	frame:RegisterEvent(event)
end

function Events.unregister(event)
	frame:UnregisterEvent(event)
end

local sig = Signal.New(
	function(event) Events.register(event) end,
	function(event) Events.unregister(event) end
)
local lists = sig.lists
Events.sig = sig

local function dispatch(_, event, ...)
	local list = lists[event]
	if not list then return end
	for i = 1, #list, 2 do
		local o = list[i + 1]
		if o.active then
			local ok, err = pcall(list[i], event, ...)
			if not ok then Fault(o, err) end
		end
	end
end
frame:SetScript("OnEvent", dispatch)

function Events.SetDispatch(fire)
	frame:SetScript("OnEvent", fire and function(_, event, ...)
		return fire(lists, event, event, ...)
	end or dispatch)
end

function Events.On(owner, event, h)
	Signal.Add(sig, event, owner, h)
end

function Events.Off(owner, event)
	Signal.Remove(sig, event, owner)
end
