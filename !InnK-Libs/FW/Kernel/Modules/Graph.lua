local _, ns = ...
if ns.legacy then return end

local concat, sort = table.concat, table.sort
local Modules = ns.Modules
local list, byId = Modules.list, Modules.byId
local L = ns.L

local function reaches(from, target, seen)
	if from == target then return true end
	seen[from] = true
	local edges = from._k.edges
	for i = 1, #edges do
		local d = edges[i]
		if not seen[d] and reaches(d, target, seen) then return true end
	end
	return false
end

local stack = {}

local function findCycles(m)
	local k = m._k
	k.mark = 1
	stack[#stack + 1] = m
	for i = 1, #k.hard do
		local d = k.hard[i]
		local mark = d._k.mark
		if mark == 1 then
			local names, from = {}, #stack
			while stack[from] ~= d do from = from - 1 end
			for j = from, #stack do names[#names + 1] = stack[j].id end
			names[#names + 1] = d.id
			local text = L["cycle: "] .. concat(names, " -> ")
			for j = from, #stack do stack[j]._k.invalid = text end
		elseif not mark then
			findCycles(d)
		end
	end
	stack[#stack] = nil
	k.mark = 2
end

local function needsCombat(m, seen)
	if m.id == "@combat" then return true end
	seen[m] = true
	local hard = m._k.hard
	for i = 1, #hard do
		local d = hard[i]
		if not seen[d] and needsCombat(d, seen) then return true end
	end
	return false
end

local function order(m, topo)
	local k = m._k
	k.mark = 1
	for i = 1, #k.edges do
		local d = k.edges[i]
		if not d._k.mark then order(d, topo) end
	end
	topo[#topo + 1] = m
	k.idx = #topo
end

function Modules.BuildGraph()
	local n = #list
	for i = 1, n do
		local k = list[i]._k
		k.hard, k.edges, k.deps = {}, {}, {}
		k.dependents, k.hardDependents, k.softDependents = {}, {}, {}
		k.mark, k.invalid, k.scope = nil, nil, nil
	end
	for i = 1, n do
		local m = list[i]
		local k = m._k
		local man = k.man
		k.unsupported = k.addon.unsupported
			or (man.ui ~= "both" and man.ui ~= ns.Env.ui and L["made for the other UI generation"])
			or nil
		for j = 1, #man.requires do
			local d = byId[man.requires[j]]
			if d then
				local dk = d._k
				k.hard[#k.hard + 1] = d
				k.edges[#k.edges + 1] = d
				k.deps[#k.deps + 1] = d
				dk.dependents[#dk.dependents + 1] = m
				dk.hardDependents[#dk.hardDependents + 1] = m
			end
		end
	end

	for i = 1, n do
		if not list[i]._k.mark then findCycles(list[i]) end
	end

	for i = 1, n do
		local m = list[i]
		local k = m._k
		for j = 1, #k.man.optional do
			local d = byId[k.man.optional[j]]
			if d and d ~= m then
				local dk = d._k
				k.deps[#k.deps + 1] = d
				dk.dependents[#dk.dependents + 1] = m
				dk.softDependents[#dk.softDependents + 1] = m
				if not reaches(d, m, {}) then k.edges[#k.edges + 1] = d end
			end
		end
		if k.man.secure and not k.invalid and needsCombat(m, {}) then
			k.invalid = L["a secure module cannot depend on @combat"]
		end
	end

	local topo = {}
	for i = 1, n do list[i]._k.mark = nil end
	for i = 1, n do
		if not list[i]._k.mark then order(list[i], topo) end
	end
	Modules.topo = topo
end

local function byIdx(a, b)
	return a._k.idx < b._k.idx
end

function Modules.Scope(root)
	local k = root._k
	if k.scope then return k.scope end
	local set, scope = {}, {}

	local function down(m)
		if set[m] then return end
		set[m] = true
		scope[#scope + 1] = m
		local hard = m._k.hardDependents
		for i = 1, #hard do down(hard[i]) end
	end
	down(root)

	local function up(m)
		local deps = m._k.deps
		for i = 1, #deps do
			local d = deps[i]
			if not set[d] then
				set[d] = true
				scope[#scope + 1] = d
				up(d)
			end
		end
	end
	for i = 1, #scope do up(scope[i]) end

	sort(scope, byIdx)
	k.scope = scope
	return scope
end
