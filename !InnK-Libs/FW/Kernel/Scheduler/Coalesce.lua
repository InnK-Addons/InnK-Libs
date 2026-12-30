local _, ns = ...
if ns.legacy then return end

local pairs = pairs
local Scheduler = ns.Scheduler

local function newQueue()
	local Coalesce = {}

	-- Во время обработки кадра тот же ключ уже можно поставить на следующий.
	local cur, other = { n = 0, seen = {} }, { n = 0, seen = {} }

	function Coalesce.Add(owner, key, h)
		ns.Util.CheckKey(key)
		local seen = cur.seen
		local s = seen[owner]
		if not s then
			s = {}
			seen[owner] = s
		end
		if s[key] then return end
		local n = cur.n
		s[key] = n + 1
		cur[n + 1], cur[n + 2], cur[n + 3] = owner, key, h
		cur.n = n + 3
	end

	local function clear(buf, owner)
		local s = buf.seen[owner]
		if not s then return end
		for _, i in pairs(s) do
			buf[i], buf[i + 1], buf[i + 2] = nil, nil, nil
		end
		buf.seen[owner] = nil
	end

	function Coalesce.RemoveOwner(owner)
		clear(cur, owner)
		clear(other, owner)
	end

	local function count(s)
		local n = 0
		if s then
			for _ in pairs(s) do n = n + 1 end
		end
		return n
	end

	function Coalesce.Count(owner)
		return count(cur.seen[owner]) + count(other.seen[owner])
	end

	local function run()
		local buf = cur
		local n = buf.n
		if n == 0 then return end
		cur, other = other, buf
		for i = 1, n, 3 do
			local owner, key, h = buf[i], buf[i + 1], buf[i + 2]
			buf[i], buf[i + 1], buf[i + 2] = nil, nil, nil
			if owner then
				buf.seen[owner][key] = nil
				Scheduler.call(owner, h)
			end
		end
		buf.n = 0
	end
	Coalesce.Run = run
	return Coalesce
end

ns.Coalesce = newQueue()
ns.Coalesce.New = newQueue
Scheduler.OnFrame(ns.Coalesce.Run)
