local _, ns = ...
if ns.legacy then return end

local GetTime, pcall, type = GetTime, pcall, type
local Fault = ns.Fault
local pub = ns.pub

local Scheduler = {}
ns.Scheduler = Scheduler

function Scheduler.plainCall(owner, fn, a, b)
	local ok, err
	if type(fn) == "string" then
		ok, err = pcall(owner[fn], owner, a, b)
	else
		ok, err = pcall(fn, a, b)
	end
	if not ok then Fault(owner, err) end
end
Scheduler.call = Scheduler.plainCall

local steps, nsteps = {}, 0
local ends, nends = {}, 0

function Scheduler.OnFrame(fn)
	nsteps = nsteps + 1
	steps[nsteps] = fn
end

function Scheduler.OnFrameEnd(fn)
	nends = nends + 1
	ends[nends] = fn
end

local frame = CreateFrame("Frame")
Scheduler.frame = frame
-- A libraries-only install has no frame work until a consumer or settings loads.
frame:Hide()

frame:SetScript("OnUpdate", function()
	local now = GetTime()
	pub.now = now
	for i = 1, nsteps do steps[i](now) end
	for i = 1, nends do ends[i]() end
	pub.frameNo = pub.frameNo + 1
end)
