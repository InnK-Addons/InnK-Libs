local _, ns = ...
if ns.legacy then return end

local debugprofilestop, InCombatLockdown = debugprofilestop, InCombatLockdown
local setmetatable, type, pairs, error = setmetatable, type, pairs, error
local create, resume, yield, status = coroutine.create, coroutine.resume, coroutine.yield, coroutine.status
local Scheduler, Fault = ns.Scheduler, ns.Fault

local CHECK = 64

local function newQueue()
	local Jobs = { budget = 3, budgetCombat = 2 }
	local assigned

	-- Привязка учитывается и в функциях, которые жизненный цикл сохранил при загрузке.
	function Jobs.Bind(owner, queue)
		assigned = assigned or {}
		assigned[owner] = queue
		if not queue and not next(assigned) then assigned = nil end
	end

	local first, last, size = nil, nil, 0
	local byOwner = {}
	local frameStart, budget, ticks, running = 0, nil, 0, nil

	local function over()
		local spent = debugprofilestop() - frameStart
		return spent > budget or spent < 0
	end

	local Job = {}
	Job.__index = Job

	function Job:Step(weight)
		ticks = ticks + (weight or 1)
		if ticks < CHECK then return end
		ticks = 0
		if running == self and over() then yield() end
	end

	function Job:Progress(done, total)
		self.done, self.total = done, total
	end

	local function unlink(job)
		local prev, after = job.prev, job.after
		if prev then prev.after = after else first = after end
		if after then after.prev = prev else last = prev end
		job.prev, job.after = nil, nil
	end

	local function append(job)
		if last then last.after = job else first = job end
		job.prev, last = last, job
	end

	local function drop(job)
		unlink(job)
		size = size - 1
		local keys = byOwner[job.owner]
		if keys and keys[job.key] == job then keys[job.key] = nil end
	end

	function Jobs.Run(owner, key, fn, opts)
		if assigned and assigned[owner] then return assigned[owner].Run(owner, key, fn, opts) end
		ns.Util.CheckKey(key)
		if type(fn) ~= "function" and type(fn) ~= "string" then
			error(ns.L["handler must be a function or a method name"], 3)
		end
		local urgent = opts and opts.urgent
		local keys = byOwner[owner]
		if not keys then
			keys = {}
			byOwner[owner] = keys
		end
		local job = keys[key]
		if job then
			if job.co and not (opts and opts.restart) then return false end
			if job.co or urgent then
				job.dead = true
				drop(job)
				job = nil
			end
		end
		if type(fn) == "string" then
			local name = fn
			fn = function(j) return owner[name](owner, j) end
		end
		if job then
			job.fn, job.opts = fn, opts
			return true
		end
		job = setmetatable({ owner = owner, key = key, fn = fn, opts = opts, spent = 0 }, Job)
		keys[key] = job
		if urgent and first then
			job.after, first.prev = first, job
			first = job
		else
			append(job)
		end
		size = size + 1
		return true
	end

	function Jobs.Cancel(owner, key)
		if assigned and assigned[owner] then return assigned[owner].Cancel(owner, key) end
		ns.Util.CheckKey(key)
		local keys = byOwner[owner]
		local job = keys and keys[key]
		if job then
			job.dead = true
			drop(job)
		end
	end

	function Jobs.CancelOwner(owner)
		if assigned and assigned[owner] then return assigned[owner].CancelOwner(owner) end
		local keys = byOwner[owner]
		if not keys then return end
		for _, job in pairs(keys) do
			job.dead = true
			drop(job)
		end
		byOwner[owner] = nil
	end

	function Jobs.Get(owner, key)
		if assigned and assigned[owner] then return assigned[owner].Get(owner, key) end
		local keys = byOwner[owner]
		return keys and keys[key]
	end

	function Jobs.Count(owner)
		if assigned and assigned[owner] then return assigned[owner].Count(owner) end
		local keys = byOwner[owner]
		local n = 0
		if keys then
			for _ in pairs(keys) do n = n + 1 end
		end
		return n
	end

	function Jobs.Size()
		return size
	end

	-- coroutine.create в Lua 5.1 принимает только Lua-функцию. Любой обработчик
	-- вызывается уже внутри resume, чтобы его ошибка не прерывала очередь.
	local function invoke(job)
		return job.fn(job)
	end

	local function run()
		local job = first
		if not job then return end
		frameStart = debugprofilestop()
		budget = InCombatLockdown() and Jobs.budgetCombat or Jobs.budget
		repeat
			if not job.co then job.co = create(invoke) end
			local t0 = debugprofilestop()
			running, ticks = job, 0
			local ok, a, b = resume(job.co, job)
			running = nil
			local spent = debugprofilestop() - t0
			job.spent = job.spent + spent
			local onSpent = Jobs.onSpent
			if onSpent then onSpent(job.owner, spent) end

			if not job.dead then
				local opts = job.opts
				if not ok then
					drop(job)
					Fault(job.owner, a)
					-- При серии ошибок Fault уже мог отключить владельца.
					if opts and opts.fail and job.owner.active then Scheduler.call(job.owner, opts.fail, a) end
				elseif status(job.co) == "dead" then
					drop(job)
					if opts and opts.done then Scheduler.call(job.owner, opts.done, a, b) end
				elseif job ~= last then
					-- Следующий кадр получит и другая работа. Пока шла корутина,
					-- перед ней могла появиться срочная задача.
					unlink(job)
					append(job)
				end
			end
			job = first
		until not job or over()
	end
	Jobs.Tick = run
	return Jobs
end

ns.Jobs = newQueue()
ns.Jobs.New = newQueue
Scheduler.OnFrame(ns.Jobs.Tick)
