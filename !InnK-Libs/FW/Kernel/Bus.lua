local _, ns = ...
if ns.legacy then return end

local Signal, Scheduler = ns.Signal, ns.Scheduler

local Bus = {}
ns.Bus = Bus

local values, providers = {}, {}
Bus.values = values

local sig = Signal.New(
	function(topic)
		local p = providers[topic]
		if p then p(true) end
	end,
	function(topic)
		local p = providers[topic]
		if p then p(false) end
	end
)
local lists = sig.lists
Bus.sig = sig
Bus.fire = Signal.Fire

function Bus.Emit(topic, ...)
	return Bus.fire(lists, topic, topic, ...)
end

function Bus.Set(topic, value)
	values[topic] = value
	return Bus.fire(lists, topic, topic, value)
end

function Bus.Get(topic)
	return values[topic]
end

function Bus.Provide(topic, onDemand)
	providers[topic] = onDemand
end

function Bus.Listen(owner, topic, h)
	Signal.Add(sig, topic, owner, h)
end

function Bus.Watch(owner, topic, h)
	Signal.Add(sig, topic, owner, h)
	local value = values[topic]
	if value ~= nil then Scheduler.call(owner, h, topic, value) end
end

function Bus.Unlisten(owner, topic)
	Signal.Remove(sig, topic, owner)
end

function Bus.RemoveOwner(owner)
	Signal.RemoveOwner(sig, owner)
end

function Bus.Count(owner)
	return Signal.Count(sig, owner)
end
