local _, ns = ...
if ns.legacy then return end

local format, InCombatLockdown, IsLoggedIn = string.format, InCombatLockdown, IsLoggedIn
local Modules = ns.Modules
local byId = Modules.byId
local Store, Events = ns.Store, ns.Events
local L = ns.L

local me = ns.Owner("InnKFW.Modules")
local dirty = false
local changedContext
local loggedIn = IsLoggedIn() and true or false
local entered, initialLogin, reload = false

function Modules.GetWorldEntry()
	return entered, initialLogin, reload
end

Events.On(me, "PLAYER_ENTERING_WORLD", function(_, initial, reloaded)
	entered, initialLogin, reload = true, initial, reloaded
	Events.Off(me, "PLAYER_ENTERING_WORLD")
end)

function Modules.MarkDirty()
	dirty = true
end

function Modules.ContextChanged(m)
	-- Для одного условия достаточно итогового значения. Разные условия требуют полного обхода.
	if changedContext and changedContext ~= m then dirty = true end
	changedContext = m
end

local function demanded(k)
	local dependents = k.dependents
	for i = 1, #dependents do
		if dependents[i]._k.want then return true end
	end
	return false
end

local function used(k)
	local dependents = k.dependents
	for i = 1, #dependents do
		if dependents[i]._k.alive then return true end
	end
	return false
end

local function label(k)
	local man = k.man
	if k.status == "ENABLED" then
		k.reason = nil
	elseif k.unsupported then
		k.status, k.reason = "UNSUPPORTED", k.unsupported
	elseif k.invalid or k.failed then
		k.status, k.reason = "FAILED", k.invalid or k.failed
	elseif k.want and not (man.service and k.can) then
		k.status, k.reason = "WAITING", k.why
	else
		k.status, k.reason = "DISABLED", nil
	end
end

-- В одной цепочке перезапусков каждый модуль может перезапуститься один раз
-- и ещё раз с пересозданием фреймов. false означает обычный Restart, nil — запроса не было.
local restarted = {}

local function reconcile(root)
	dirty, changedContext = false, nil
	if Modules.graphDirty then
		Modules.graphDirty = false
		Modules.BuildGraph()
	end
	local list = root and Modules.Scope(root) or Modules.topo
	local n = #list

	for i = n, 1, -1 do
		local m = list[i]
		local k = m._k
		local man = k.man
		if man.context then
			k.want = demanded(k)
			Modules.syncContext(m, k.want)
		elseif man.service then
			k.want = demanded(k)
		elseif k.addon.ready then
			k.want = Store.GetWanted(m)
		else
			k.want = man.default
		end
	end

	for i = 1, n do
		local m = list[i]
		local k = m._k
		local man = k.man
		local can, why = k.want, nil
		if can then
			if k.unsupported or k.invalid or k.failed or k.storm then
				can = false
			elseif man.context then
				can, why = k.cond, L["the condition is not met"]
			elseif not k.addon.ready then
				can, why = false, L["the addon is not loaded yet"]
			else
				for j = 1, #man.requires do
					local id = man.requires[j]
					local d = byId[id]
					if not d then
						can, why = false, format(L["no module %s"], id)
						break
					elseif not d._k.can then
						can, why = false, format(L["waiting for %s"], id)
						break
					end
				end
			end
		end
		k.can, k.why = can, not can and why or nil
	end

	local secure = false
	for i = n, 1, -1 do
		local k = list[i]._k
		k.alive = k.can and (not k.man.service or used(k))
	end
	for i = 1, n do
		local k = list[i]._k
		local alive = k.alive
		local enabled = k.status == "ENABLED"
		local down = enabled and (not alive or k.restart) or false
		if enabled and not down then
			for j = 1, #k.hard do
				if k.hard[j]._k.down then
					down = true
					break
				end
			end
		end
		-- Запоминаем план до первого OnDisable/OnRelease.
		if k.restart then restarted[k] = k.rebuild or false end
		k.down = down
		k.up = alive and (down or not enabled) or false
		k.blocked = nil
		if k.man.secure and (down or k.up) then secure = true end
	end

	if secure and InCombatLockdown() then
		-- Сохраняем работающие зависимости защищённых модулей до выхода из боя.
		-- Независимым ветвям графа не нужно ждать этой операции.
		for i = n, 1, -1 do
			local k = list[i]._k
			if k.blocked or (k.man.secure and (k.down or k.up)) then
				k.blocked, k.down, k.up = true, false, false
				if k.status == "ENABLED" then
					for j = 1, #k.hard do
						local d = k.hard[j]._k
						if d.down then d.blocked = true end
					end
				else
					k.why = L["waiting for combat to end"]
				end
			end
		end
		for i = 1, n do
			local k = list[i]._k
			if k.down and k.alive and not k.restart then
				local keep = true
				for j = 1, #k.hard do
					if k.hard[j]._k.down then keep = false break end
				end
				if keep then k.down, k.up = false, false end
			end
		end
		ns.AfterCombat.Add(me, "reconcile", Modules.MarkDirty)
	end

	for i = n, 1, -1 do
		local m = list[i]
		if m._k.down then Modules.Disable(m) end
	end

	for i = 1, n do
		local m = list[i]
		local k = m._k
		if k.up then
			local ready = true
			for j = 1, #k.hard do
				local d = k.hard[j]
				if d._k.status ~= "ENABLED" then
					ready, k.why = false, format(L["waiting for %s"], d.id)
					break
				end
			end
			if ready then
				-- При включении уже учитываются запросы, пришедшие до него.
				if k.restart then restarted[k] = k.rebuild or false end
				Modules.Enable(m)
			end
		end
	end

	local pending = false
	for i = 1, n do
		local k = list[i]._k
		if k.restart and not k.blocked then
			if restarted[k] ~= nil and (restarted[k] or not k.rebuild) then
				k.restart, k.rebuild = nil, nil
			else
				pending = true
			end
		end
		k.down, k.up = false, false
		label(k)
	end
	if pending then dirty = true else wipe(restarted) end
end

local running = false
local function run(root)
	-- Внутри OnEnable/OnRelease план переходов ещё не завершён.
	-- Повторный запрос подберёт следующий Flush, без рекурсии и циклов.
	if running then
		dirty = true
		return false
	end
	running = true
	local ok, err = pcall(reconcile, root)
	running = false
	if not ok then
		wipe(restarted)
		error(err, 0)
	end
	return true
end

function Modules.Reconcile()
	return run()
end

function Modules.Flush()
	if not loggedIn then return end
	if dirty or Modules.graphDirty then
		Modules.Reconcile()
	elseif changedContext then
		run(changedContext)
	end
end

ns.Scheduler.OnFrameEnd(Modules.Flush)

ns.Addons.onReady = function()
	Modules.graphDirty = true
	dirty = true
end

if not loggedIn then
	Events.On(me, "PLAYER_LOGIN", function()
		loggedIn = true
		Events.Off(me, "PLAYER_LOGIN")
		Modules.Reconcile()
	end)
end
