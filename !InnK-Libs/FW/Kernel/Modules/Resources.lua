local _, ns = ...
if ns.legacy then return end

local pcall, error, type, format = pcall, error, type, string.format
local Modules = ns.Modules
local byId = Modules.byId
local Events, Bus, Timers, Coalesce = ns.Events, ns.Bus, ns.Timers, ns.Coalesce
local Slash, AfterCombat, Pool, Fault = ns.Slash, ns.AfterCombat, ns.Pool, ns.Fault
local Hooks, Jobs, ChatFilter = ns.Hooks, ns.Jobs, ns.ChatFilter
local L = ns.L

local Signal = ns.Signal
local P = Modules.proto

local function dead()
	error(L["resources can be registered only while the module is enabled"], 3)
end

function P:On(event, h)
	if not self.active then dead() end
	Events.On(self, event, h)
end

function P:Off(event)
	Events.Off(self, event)
end

function P:OnFor(target, event, h)
	if not self.active then dead() end
	Signal.AddFor(Events.sig, event, self, target, h)
end

function P:OffFor(target, event)
	Signal.RemoveFor(Events.sig, event, self, target)
end

function P:OnUnit(event, u1, u2, h)
	if not self.active then dead() end
	Events.OnUnit(self, event, u1, u2, h)
end

function P:Listen(topic, h)
	if not self.active then dead() end
	Bus.Listen(self, topic, h)
end

function P:ListenFor(target, topic, h)
	if not self.active then dead() end
	Signal.AddFor(Bus.sig, topic, self, target, h)
end

function P:UnlistenFor(target, topic)
	Signal.RemoveFor(Bus.sig, topic, self, target)
end

function P:Watch(topic, h)
	if not self.active then dead() end
	Bus.Watch(self, topic, h)
end

function P:Unlisten(topic)
	Bus.Unlisten(self, topic)
end

function P:Emit(topic, ...)
	return Bus.Emit(topic, ...)
end

function P:Hook(target, name, h)
	if not self.active then dead() end
	Hooks.Add(self, target, name, h)
end

function P:HookScript(frame, script, h)
	if not self.active then dead() end
	Hooks.AddScript(self, frame, script, h)
end

function P:Job(key, fn, opts)
	if not self.active then dead() end
	return Jobs.Run(self, key, fn, opts)
end

function P:CancelJob(key)
	Jobs.Cancel(self, key)
end

function P:ChatFilter(event, h)
	if not self.active then dead() end
	ChatFilter.Add(self, event, h)
end

function P:After(delay, h)
	if not self.active then dead() end
	Timers.After(self, delay, h)
end

function P:Every(period, h)
	if not self.active then dead() end
	Timers.Every(self, period, h)
end

function P:Ticker(key, period, h)
	if not self.active then dead() end
	Timers.Ticker(self, key, period, h)
end

function P:Timer(key, delay, h)
	if not self.active then dead() end
	Timers.Set(self, key, delay, h)
end
P.Debounce = P.Timer

function P:Throttle(key, interval, h)
	if not self.active then dead() end
	Timers.Throttle(self, key, interval, h)
end

function P:Cancel(key)
	Timers.Cancel(self, key)
end

function P:NextFrame(key, h)
	if not self.active then dead() end
	Coalesce.Add(self, key, h)
end

function P:AfterCombat(key, h)
	if not self.active then dead() end
	AfterCombat.Add(self, key, h)
end

function P:Frame(key, ftype, parent, template, name)
	if not self.active then dead() end
	return Pool.Frame(self, key, ftype, parent, template, name)
end

function P:FramePool(key, factory)
	if not self.active then dead() end
	return Pool.FramePool(self, key, factory)
end

function P:Slash(cmd, h)
	if not self.active then dead() end
	Slash.Add(self, cmd, h)
end

local releases = {}

function P:OnRelease(fn)
	if not self.active then dead() end
	if type(fn) ~= "function" then error(L["handler must be a function or a method name"], 2) end
	local list = releases[self]
	if not list then
		list = {}
		releases[self] = list
	end
	list[#list + 1] = fn
end

function P:Use(id)
	if not self._k.man.uses[id] then
		error(format(L["%s is not listed in requires or optional"], id), 2)
	end
	local m = byId[id]
	return m and m.active and m or nil
end

local function runReleases(m)
	local list = releases[m]
	if not list then return end
	for i = #list, 1, -1 do
		local fn = list[i]
		list[i] = nil
		local ok, err = pcall(fn, m)
		if not ok then Fault(m, err) end
	end
end

local function countReleases(m)
	local list = releases[m]
	return list and #list or 0
end

Modules.AddReleaser("events", Events.RemoveOwner, Events.Count)
Modules.AddReleaser("bus", Bus.RemoveOwner, Bus.Count)
Modules.AddReleaser("hooks", Hooks.RemoveOwner, Hooks.Count)
Modules.AddReleaser("timers", Timers.CancelOwner, Timers.Count)
Modules.AddReleaser("nextframe", Coalesce.RemoveOwner, Coalesce.Count)
Modules.AddReleaser("jobs", Jobs.CancelOwner, Jobs.Count)
Modules.AddReleaser("slash", Slash.RemoveOwner, Slash.Count)
Modules.AddReleaser("chatfilter", ChatFilter.RemoveOwner, ChatFilter.Count)
Modules.AddReleaser("aftercombat", AfterCombat.RemoveOwner, AfterCombat.Count)
Modules.AddReleaser("onrelease", runReleases, countReleases)
Modules.SetFrameReleaser("frames", Pool.ParkOwner, Pool.Count)
