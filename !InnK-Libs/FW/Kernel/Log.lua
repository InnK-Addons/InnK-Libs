local _, ns = ...
if ns.legacy then return end

local time, min = time, math.min

local SIZE = 256
local ring, head, count = {}, 0, 0

local Log = {}
ns.Log = Log

function Log.Add(owner, level, text)
	if level == "debug" and not ns.debug then return end
	head = head % SIZE + 1
	local e = ring[head]
	if not e then
		e = {}
		ring[head] = e
	end
	e.t, e.id, e.level, e.text = time(), owner and owner.id or "InnKFW", level, text
	if count < SIZE then count = count + 1 end
end

function Log.Each(fn, limit)
	local n = min(limit or count, count)
	for i = n - 1, 0, -1 do
		local e = ring[(head - 1 - i) % SIZE + 1]
		fn(e.t, e.id, e.level, e.text)
	end
end
