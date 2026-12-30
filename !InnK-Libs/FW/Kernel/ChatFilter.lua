local _, ns = ...
if ns.legacy then return end

local pcall = pcall
local Signal, Fault = ns.Signal, ns.Fault

local ChatFilter = {}
ns.ChatFilter = ChatFilter

local filters = {}
ChatFilter.filters = filters

local sig = Signal.New(
	function(event) ChatFrame_AddMessageEventFilter(event, filters[event]) end,
	function(event) ChatFrame_RemoveMessageEventFilter(event, filters[event]) end
)
local lists = sig.lists

local function make(event)
	return function(_, _, ...)
		local list = lists[event]
		if not list then return false end
		for i = 1, #list, 2 do
			local o = list[i + 1]
			if o.active then
				local ok, hide = pcall(list[i], event, ...)
				if not ok then
					Fault(o, hide)
				elseif hide then
					return true
				end
			end
		end
		return false
	end
end

function ChatFilter.Add(owner, event, h)
	if not filters[event] then filters[event] = make(event) end
	Signal.Add(sig, event, owner, h)
end

function ChatFilter.RemoveOwner(owner)
	Signal.RemoveOwner(sig, owner)
end

function ChatFilter.Count(owner)
	return Signal.Count(sig, owner)
end
