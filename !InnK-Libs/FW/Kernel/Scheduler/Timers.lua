local _, ns = ...
if ns.legacy then return end

local GetTime, pairs, error = GetTime, pairs, error
local floor, huge = math.floor, math.huge
local Scheduler = ns.Scheduler
local L = ns.L

local function newQueue(clock)
	clock = clock or GetTime
	local Timers = {}
	local assigned

	-- Привязка учитывается и в функциях, которые жизненный цикл сохранил при загрузке.
	function Timers.Bind(owner, queue)
		assigned = assigned or {}
		assigned[owner] = queue
		if not queue and not next(assigned) then assigned = nil end
	end

	local heap, size = {}, 0
	local free, nfree = {}, 0
	local MAX_FREE = 256
	local all = {}
	local named = {}
	local runNow

	local function up(i)
		local rec = heap[i]
		local due = rec.heapDue
		while i > 1 do
			local p = floor(i / 2)
			local parent = heap[p]
			if parent.heapDue <= due then break end
			heap[i], parent.index = parent, i
			i = p
		end
		heap[i], rec.index = rec, i
	end

	local function down(i)
		local rec = heap[i]
		local due = rec.heapDue
		while true do
			local c = i * 2
			if c > size then break end
			if c < size and heap[c + 1].heapDue < heap[c].heapDue then c = c + 1 end
			local child = heap[c]
			if child.heapDue >= due then break end
			heap[i], child.index = child, i
			i = c
		end
		heap[i], rec.index = rec, i
	end

	-- Индекс хранится в записи, поэтому отмена сразу освобождает замыкание и владельца.
	local function remove(rec)
		local i = rec.index
		local last = heap[size]
		heap[size] = nil
		size = size - 1
		if i <= size then
			heap[i] = last
			if last.heapDue < rec.heapDue then up(i) else down(i) end
		end
		local owner = rec.owner
		all[owner][rec] = nil
		if rec.key ~= nil then named[owner][rec.key] = nil end
		if nfree < MAX_FREE then
			rec.fn, rec.owner, rec.key, rec.period, rec.throttle, rec.idle = nil, nil, nil, nil, nil, nil
			nfree = nfree + 1
			free[nfree] = rec
		end
	end

	local function deadline(delay)
		local due = clock() + delay
		if not (due < huge and due > -huge) then error(L["timer period must be positive"], 4) end
		if runNow and due <= runNow then return runNow + 0.001 end
		return due
	end

	local function add(owner, key, delay, fn, period)
		local due = deadline(delay)
		local rec
		if nfree > 0 then
			rec = free[nfree]
			free[nfree] = nil
			nfree = nfree - 1
		else
			rec = {}
		end
		rec.due, rec.heapDue, rec.fn, rec.owner, rec.key, rec.period = due, due, fn, owner, key, period

		local set = all[owner]
		if not set then
			set = {}
			all[owner] = set
		end
		if key ~= nil then
			local keys = named[owner]
			if not keys then
				keys = {}
				named[owner] = keys
			end
			keys[key] = rec
		end
		set[rec] = true

		size = size + 1
		heap[size] = rec
		up(size)
		return rec
	end

	function Timers.After(owner, delay, fn)
		if assigned and assigned[owner] then return assigned[owner].After(owner, delay, fn) end
		add(owner, nil, delay, fn)
	end

	function Timers.Every(owner, period, fn)
		if assigned and assigned[owner] then return assigned[owner].Every(owner, period, fn) end
		if not (period > 0 and period < huge) then error(L["timer period must be positive"], 3) end
		add(owner, nil, period, fn, period)
	end

	local function setNamed(owner, key, delay, fn, period)
		ns.Util.CheckKey(key)
		local keys = named[owner]
		local rec = keys and keys[key]
		if rec then
			local due = deadline(delay)
			rec.due, rec.fn, rec.period, rec.throttle, rec.idle = due, fn, period, nil, nil
			if due < rec.heapDue then
				rec.heapDue = due
				up(rec.index)
			end
			return
		end
		add(owner, key, delay, fn, period)
	end

	function Timers.Set(owner, key, delay, fn)
		if assigned and assigned[owner] then return assigned[owner].Set(owner, key, delay, fn) end
		setNamed(owner, key, delay, fn)
	end

	function Timers.Ticker(owner, key, period, fn)
		if assigned and assigned[owner] then return assigned[owner].Ticker(owner, key, period, fn) end
		if not (period > 0 and period < huge) then error(L["timer period must be positive"], 3) end
		setNamed(owner, key, period, fn, period)
	end

	function Timers.Throttle(owner, key, interval, fn)
		if assigned and assigned[owner] then return assigned[owner].Throttle(owner, key, interval, fn) end
		ns.Util.CheckKey(key)
		if not (interval > 0 and interval < huge) then error(L["timer period must be positive"], 3) end
		local keys = named[owner]
		local rec = keys and keys[key]
		if rec and rec.throttle then
			rec.idle, rec.fn, rec.throttle = nil, fn, interval
			return
		end
		if rec then remove(rec) end
		add(owner, key, 0, fn).throttle = interval
	end

	function Timers.Cancel(owner, key)
		if assigned and assigned[owner] then return assigned[owner].Cancel(owner, key) end
		ns.Util.CheckKey(key)
		local keys = named[owner]
		local rec = keys and keys[key]
		if rec then remove(rec) end
	end

	function Timers.CancelOwner(owner)
		if assigned and assigned[owner] then return assigned[owner].CancelOwner(owner) end
		local set = all[owner]
		if not set then return end
		for rec in pairs(set) do remove(rec) end
		all[owner], named[owner] = nil, nil
	end

	function Timers.Count(owner)
		if assigned and assigned[owner] then return assigned[owner].Count(owner) end
		local set = all[owner]
		local n = 0
		if set then
			for _ in pairs(set) do n = n + 1 end
		end
		return n
	end

	function Timers.Size()
		return size
	end

	local function run(now)
		local rec = heap[1]
		if not rec or rec.heapDue > now then return end
		runNow = now
		repeat
			if rec.due > rec.heapDue then
				rec.heapDue = rec.due
				down(1)
			elseif rec.idle then
				remove(rec)
			else
				local owner, fn = rec.owner, rec.fn
				if rec.period then
					local due = rec.due + rec.period
					if due <= now then due = now + rec.period end
					if due <= now then due = now + 0.001 end
					rec.due, rec.heapDue = due, due
					down(1)
				elseif rec.throttle then
					local due = now + rec.throttle
					if due <= now then due = now + 0.001 end
					rec.idle, rec.due, rec.heapDue = true, due, due
					down(1)
				else
					remove(rec)
				end
				Scheduler.call(owner, fn)
			end
			rec = heap[1]
		until not rec or rec.heapDue > now
		runNow = nil
	end
	Timers.Run = run
	return Timers
end

ns.Timers = newQueue()
ns.Timers.New = newQueue
Scheduler.OnFrame(ns.Timers.Run)
