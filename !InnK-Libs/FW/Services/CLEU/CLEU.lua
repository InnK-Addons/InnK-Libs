local ns = select(2, ...) or InnKFW._ns
if ns.legacy then return end

local pcall, next, error = pcall, next, error
local Signal, Fault, Modules = ns.Signal, ns.Fault, ns.Modules
local L = ns.L

local EVENT = "COMBAT_LOG_EVENT_UNFILTERED"

local CLEU = ns.CLEU or {}
ns.CLEU = CLEU

local M = Modules.New("InnKFW.CLEU", {
	service = true,
	title = L["Combat log"],
	defaults = { profile = { watchdog = false } },
})
CLEU.module = M

if not CLEU.sig then
	CLEU.state = { n = 0 }
	CLEU.sig = Signal.New(function() CLEU.Demand() end, function() CLEU.Demand() end)
	Modules.AddReleaser("cleu",
		function(o) Signal.RemoveOwner(CLEU.sig, o) end,
		function(o) return Signal.Count(CLEU.sig, o) end)
end
local sig, state = CLEU.sig, CLEU.state
local lists = sig.lists

function CLEU.NewDispatch(listeners, counter)
	return function(_, _, ts, sub, ...)
		counter.n = counter.n + 1
		local list = listeners[sub]
		if list then
			for i = 1, #list, 2 do
				local o = list[i + 1]
				if o.active then
					local ok, err = pcall(list[i], ts, sub, ...)
					if not ok then Fault(o, err) end
				end
			end
		end
		list = listeners["*"]
		if list then
			for i = 1, #list, 2 do
				local o = list[i + 1]
				if o.active then
					local ok, err = pcall(list[i], ts, sub, ...)
					if not ok then Fault(o, err) end
				end
			end
		end
	end
end

local dispatch = CLEU.NewDispatch(lists, state)

function CLEU.Demand()
	local frame = CLEU.frame
	if not frame then return end
	if next(lists) then
		frame:RegisterEvent(EVENT)
	else
		frame:UnregisterEvent(EVENT)
	end
end

local function install(fire)
	CLEU.dispatch = fire and function(_, _, ts, sub, ...)
		state.n = state.n + 1
		fire(lists, sub, ts, sub, ...)
		return fire(lists, "*", ts, sub, ...)
	end or dispatch
	if CLEU.frame then CLEU.frame:SetScript("OnEvent", CLEU.dispatch) end
end
ns.Prof.SetPoint("cleu", install)

function M:OnEnable()
	local frame = self:Frame("events", "Frame")
	frame:SetScript("OnEvent", CLEU.dispatch)
	CLEU.frame = frame
	CLEU.Demand()
	CLEU.StartWatchdog(self)
end

function M:OnDisable()
	CLEU.frame = nil
end

function Modules.proto:CLEU(sub, h)
	if not self.active then error(L["resources can be registered only while the module is enabled"], 2) end
	if not (self._k.man.uses["InnKFW.CLEU"] and M.active) then error(L["InnKFW.CLEU must be listed in requires"], 2) end
	Signal.Add(sig, sub, self, h)
end

function Modules.proto:OffCLEU(sub)
	Signal.Remove(sig, sub, self)
end
