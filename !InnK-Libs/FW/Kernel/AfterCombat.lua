local _, ns = ...
if ns.legacy then return end

local pairs, next, InCombatLockdown, type, error = pairs, next, InCombatLockdown, type, error
local Events, Bus, Scheduler = ns.Events, ns.Bus, ns.Scheduler

local TOPIC = "InnKFW.Combat"

local AfterCombat = {}
ns.AfterCombat = AfterCombat

local me = ns.Owner("InnKFW.AfterCombat")
local pending = {}
local npending, watched, listening = 0, false, false

local function call(owner, key, h)
	Scheduler.call(owner, h, key)
end

local sync, retry

local function onEnter()
	if retry then retry:Hide() end
	if watched then Bus.Set(TOPIC, true) end
end

local function onLeave()
	-- PLAYER_REGEN_ENABLED may arrive before the secure lock is released.
	-- The scheduler can still be asleep if only the settings were requested.
	if InCombatLockdown() then
		if not retry then
			retry = CreateFrame("Frame")
			retry:SetScript("OnUpdate", onLeave)
		end
		retry:Show()
		return
	end
	if retry then retry:Hide() end
	if watched then Bus.Set(TOPIC, false) end
	for owner, keys in pairs(pending) do
		for key, h in pairs(keys) do
			keys[key] = nil
			npending = npending - 1
			if owner.active then call(owner, key, h) end
		end
		if pending[owner] == keys and not next(keys) then pending[owner] = nil end
	end
	sync()
end

function sync()
	local need = watched or npending > 0
	if need == listening then return end
	listening = need
	if need then
		Events.On(me, "PLAYER_REGEN_DISABLED", onEnter)
		Events.On(me, "PLAYER_REGEN_ENABLED", onLeave)
	else
		if retry then retry:Hide() end
		Events.Off(me, "PLAYER_REGEN_DISABLED")
		Events.Off(me, "PLAYER_REGEN_ENABLED")
	end
end

function AfterCombat.Add(owner, key, h)
	ns.Util.CheckKey(key)
	if type(h) ~= "function" and type(h) ~= "string" then
		error(ns.L["handler must be a function or a method name"], 3)
	end
	local keys = pending[owner]
	if not InCombatLockdown() then
		if keys and keys[key] ~= nil then
			keys[key] = nil
			npending = npending - 1
			if not next(keys) then pending[owner] = nil end
			sync()
		end
		return call(owner, key, h)
	end
	if not keys then
		keys = {}
		pending[owner] = keys
	end
	if keys[key] == nil then npending = npending + 1 end
	keys[key] = h
	sync()
end

function AfterCombat.RemoveOwner(owner)
	local keys = pending[owner]
	if not keys then return end
	pending[owner] = nil
	for key in pairs(keys) do
		keys[key] = nil
		npending = npending - 1
	end
	sync()
end

function AfterCombat.Count(owner)
	local keys = pending[owner]
	local n = 0
	if keys then
		for _ in pairs(keys) do n = n + 1 end
	end
	return n
end

Bus.Provide(TOPIC, function(on)
	watched = on
	if on then Bus.values[TOPIC] = InCombatLockdown() and true or false end
	sync()
end)

ns.Pool.defer = function(f)
	AfterCombat.Add(me, f, ns.Pool.ParkDeferred)
end
