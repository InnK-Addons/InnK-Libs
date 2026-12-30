local _, ns = ...
if ns.legacy then return end

local pcall, type, pairs, wipe, sort = pcall, type, pairs, wipe, table.sort
local stop, InCombatLockdown = debugprofilestop, InCombatLockdown
local Signal, Fault, Events, Scheduler = ns.Signal, ns.Fault, ns.Events, ns.Scheduler

local Prof = { on = false }
ns.Prof = Prof

local me = ns.Owner("InnKFW.Prof")
local total, combat, calls = {}, {}, {}
local nested, inCombat = 0, false
local points = {}
local baseFire, baseCall

local function add(o, dt)
	total[o] = (total[o] or 0) + dt
	calls[o] = (calls[o] or 0) + 1
	if inCombat then combat[o] = (combat[o] or 0) + dt end
end

local function fire(lists, key, ...)
	local list = lists[key]
	if not list then return end
	for i = 1, #list, 2 do
		local o = list[i + 1]
		if o.active then
			local outer = nested
			nested = 0
			local t0 = stop()
			local ok, err = pcall(list[i], ...)
			local dt = stop() - t0
			add(o, dt - nested)
			nested = outer + dt
			local sample = Prof.sample
			if sample then sample(o, key, dt) end
			if not ok then Fault(o, err) end
		end
	end
end

local function call(owner, fn, a, b)
	local outer = nested
	nested = 0
	local t0 = stop()
	local ok, err
	if type(fn) == "string" then
		ok, err = pcall(owner[fn], owner, a, b)
	else
		ok, err = pcall(fn, a, b)
	end
	local dt = stop() - t0
	add(owner, dt - nested)
	nested = outer + dt
	local sample = Prof.sample
	if sample then sample(owner, fn, dt) end
	if not ok then Fault(owner, err) end
end

local function apply(f, c)
	Events.SetDispatch(f)
	ns.Bus.fire = f or Signal.Fire
	ns.Hooks.fire = f or Signal.Fire
	Scheduler.call = c or Scheduler.plainCall
	for _, point in pairs(points) do point(f) end
end

function Prof.SetPoint(name, point)
	points[name] = point
	if Prof.on then point(fire) else point(baseFire) end
end

function Prof.SetBase(f, c)
	baseFire, baseCall = f, c
	if not Prof.on then apply(f, c) end
end

function Prof.Enable()
	if Prof.on then return end
	wipe(total)
	wipe(combat)
	wipe(calls)
	nested, inCombat = 0, InCombatLockdown() and true or false
	Prof.on = true
	Prof.since = stop()
	apply(fire, call)
	ns.Jobs.onSpent = add
	Events.On(me, "PLAYER_REGEN_DISABLED", function() inCombat = true end)
	Events.On(me, "PLAYER_REGEN_ENABLED", function() inCombat = false end)
end

function Prof.Disable()
	if not Prof.on then return end
	Prof.on = false
	Prof.elapsed = stop() - Prof.since
	ns.Jobs.onSpent = nil
	Events.RemoveOwner(me)
	apply(baseFire, baseCall)
end

function Prof.Report()
	local rows = {}
	for o, ms in pairs(total) do
		rows[#rows + 1] = { id = o.id or "?", ms = ms, calls = calls[o], combat = combat[o] or 0 }
	end
	sort(rows, function(a, b) return a.ms > b.ms end)
	return rows, Prof.on and stop() - Prof.since or Prof.elapsed or 0
end
