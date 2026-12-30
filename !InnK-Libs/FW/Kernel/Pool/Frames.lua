local _, ns = ...
if ns.legacy then return end

local CreateFrame, InCombatLockdown, UIParent = CreateFrame, InCombatLockdown, UIParent
local pairs, setmetatable, getmetatable = pairs, setmetatable, getmetatable

local Pool = ns.Pool

local parking = CreateFrame("Frame")
parking:Hide()
ns.parking = parking

local owned = {}
local parked = {}
local waiting = {}
Pool.owned, Pool.parked = owned, parked

-- Only the most recent operation is relevant. Parking supersedes the
-- hide queued by ReleaseAll, and reacquiring the frame cancels both.
function Pool.CombatQueue()
	if InCombatLockdown() then return Pool.defer end
end

local function postpone(f, action)
	local enqueue = Pool.CombatQueue()
	if not enqueue or not f:IsProtected() then return false end
	local pending = waiting[f]
	waiting[f] = action
	if not pending then enqueue(f) end
	return true
end

local function hide(f)
	if not postpone(f, hide) then f:Hide() end
end

local function park(f)
	if parked[f] or postpone(f, park) then return end
	local parent = f:GetParent()
	f:Hide()
	f:UnregisterAllEvents()
	f:ClearAllPoints()
	f:SetParent(parking)
	parked[f] = parent or UIParent
end

function Pool.ParkDeferred(f)
	local action = waiting[f]
	if action then
		waiting[f] = nil
		action(f)
	end
end

local function unpark(f, parent)
	waiting[f] = nil
	local old = parked[f]
	if old then
		parked[f] = nil
		f:SetParent(parent or old)
	end
end

local FramePool = {}
FramePool.__index = FramePool

function FramePool:Acquire()
	local n = #self.free
	local f = self.free[n]
	if f then
		self.free[n] = nil
		unpark(f)
	else
		f = self.factory()
	end
	self.used[#self.used + 1] = f
	return f
end

function FramePool:ReleaseAll()
	local used, free = self.used, self.free
	for i = #used, 1, -1 do
		local f = used[i]
		hide(f)
		free[#free + 1] = f
		used[i] = nil
	end
end

local function slots(owner)
	local t = owned[owner]
	if not t then
		t = {}
		owned[owner] = t
	end
	return t
end

function Pool.Frame(owner, key, ftype, parent, template, name)
	local frames = slots(owner)
	local f = frames[key]
	if f then
		unpark(f, parent or UIParent)
	else
		f = CreateFrame(ftype or "Frame", name, parent or UIParent, template)
		frames[key] = f
	end
	return f
end

function Pool.FramePool(owner, key, factory)
	local frames = slots(owner)
	local p = frames[key]
	if not p then
		p = setmetatable({ free = {}, used = {} }, FramePool)
		frames[key] = p
	end
	p.factory = factory
	return p
end

function Pool.ParkOwner(owner)
	local frames = owned[owner]
	if not frames then return end
	for _, f in pairs(frames) do
		if getmetatable(f) == FramePool then
			f:ReleaseAll()
			for i = 1, #f.free do park(f.free[i]) end
		else
			park(f)
		end
	end
end

function Pool.DropOwner(owner)
	Pool.ParkOwner(owner)
	owned[owner] = nil
end

function Pool.Each(owner, fn)
	local frames = owned[owner]
	if not frames then return end
	for key, f in pairs(frames) do
		if getmetatable(f) == FramePool then
			for i = 1, #f.used do fn(key, f.used[i]) end
			for i = 1, #f.free do fn(key, f.free[i]) end
		else
			fn(key, f)
		end
	end
end

local live
local function countLive(_, f)
	if not parked[f] then live = live + 1 end
end

function Pool.Count(owner)
	live = 0
	Pool.Each(owner, countLive)
	return live
end
