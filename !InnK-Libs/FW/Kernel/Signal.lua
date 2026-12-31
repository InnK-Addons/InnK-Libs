local _, ns = ...
if ns.legacy then return end

local pcall, type, pairs, error = pcall, type, pairs, error
local setmetatable, getmetatable = setmetatable, getmetatable
local Fault = ns.Fault
local L = ns.L

local Signal = {}
ns.Signal = Signal

function Signal.New(onFirst, onLast)
	return { lists = {}, owners = {}, onFirst = onFirst, onLast = onLast }
end

function Signal.Fire(lists, key, ...)
	local list = lists[key]
	if not list then return end
	for i = 1, #list, 2 do
		local o = list[i + 1]
		if o.active then
			local ok, err = pcall(list[i], ...)
			if not ok then Fault(o, err) end
		end
	end
end

local function snapshot(lists, key)
	local source = getmetatable(lists).groups[key]
	if not source then return end
	local out, n = {}, 0
	for i = 1, #source, 2 do
		local item, owner = source[i], source[i + 1]
		if type(item) == "table" then
			if item.main then
				out[n + 1], out[n + 2], n = item.main, owner, n + 2
			end
			local node = item.first
			while node do
				out[n + 1], out[n + 2], n = node.call, owner, n + 2
				node = node.next
			end
		else
			out[n + 1], out[n + 2], n = item, owner, n + 2
		end
	end
	lists[key] = out
	return out
end

local function replace(sig, key, list, grouped)
	if grouped or (sig.groups and sig.groups[key]) then
		if not sig.groups then
			sig.groups = {}
			setmetatable(sig.lists, { __index = snapshot, groups = sig.groups })
		end
		sig.groups[key], sig.lists[key] = list, nil
	else
		sig.lists[key] = list
	end
end

local function put(sig, key, owner, h)
	local old = sig.groups and sig.groups[key] or sig.lists[key]
	local new, n, replaced = {}, 0, false
	if old then
		n = #old
		for i = 1, n, 2 do
			local o = old[i + 1]
			if o == owner then
				new[i] = h
				replaced = true
			else
				new[i] = old[i]
			end
			new[i + 1] = o
		end
	end
	if not replaced then new[n + 1], new[n + 2] = h, owner end
	replace(sig, key, new, type(h) == "table")

	local keys = sig.owners[owner]
	if not keys then
		keys = {}
		sig.owners[owner] = keys
	end
	keys[key] = h
	if not old and sig.onFirst then sig.onFirst(key) end
end

function Signal.Add(sig, key, owner, h)
	if type(h) == "string" then
		local name = h
		h = function(...) return owner[name](owner, ...) end
	elseif type(h) ~= "function" then
		error(L["handler must be a function or a method name"], 3)
	end
	local keys = sig.owners[owner]
	local entry = keys and keys[key]
	if type(entry) == "table" then
		entry.main, sig.lists[key] = h, nil
	else
		put(sig, key, owner, h)
	end
end

local function unlink(sig, key, owner, keys)
	keys[key] = nil

	local old = sig.groups and sig.groups[key] or sig.lists[key]
	if #old == 2 then
		replace(sig, key, nil)
		if sig.onLast then sig.onLast(key) end
		return
	end
	local new, n = {}, 0
	for i = 1, #old, 2 do
		if old[i + 1] ~= owner then
			new[n + 1], new[n + 2] = old[i], old[i + 1]
			n = n + 2
		end
	end
	replace(sig, key, new)
end

function Signal.Remove(sig, key, owner)
	local keys = sig.owners[owner]
	local entry = keys and keys[key]
	if type(entry) == "table" then
		entry.main, sig.lists[key] = nil, nil
	elseif entry then
		unlink(sig, key, owner, keys)
	end
end

function Signal.AddFor(sig, key, owner, target, h)
	if target == nil then error(L["a subscription target is required"], 3) end
	if h == nil then h = key end
	if type(h) ~= "string" and type(h) ~= "function" then
		error(L["handler must be a function or a method name"], 3)
	end
	local keys = sig.owners[owner]
	local group = keys and keys[key]
	local fresh = type(group) ~= "table"
	if fresh then group = { main = group, nodes = {}, count = 0 } end
	local node = group.nodes[target]
	if node and node.h == h then return end
	if not node then
		node = { prev = group.last }
		if group.last then group.last.next = node else group.first = node end
		group.nodes[target], group.last = node, node
		group.count = group.count + 1
	end
	node.h = h
	if type(h) == "string" then
		node.call = function(...) return target[h](target, ...) end
	else
		node.call = function(...) return h(target, ...) end
	end
	if fresh then put(sig, key, owner, group) else sig.lists[key] = nil end
end

local function removeTarget(sig, key, owner, keys, target)
	local group = keys[key]
	if type(group) ~= "table" then return end
	local node = group.nodes[target]
	if not node then return end
	if node.prev then node.prev.next = node.next else group.first = node.next end
	if node.next then node.next.prev = node.prev else group.last = node.prev end
	group.nodes[target], sig.lists[key] = nil, nil
	group.count = group.count - 1
	if group.count == 0 then
		if group.main then
			put(sig, key, owner, group.main)
		else
			unlink(sig, key, owner, keys)
		end
	end
end

function Signal.RemoveFor(sig, key, owner, target)
	local keys = sig.owners[owner]
	if not keys then return end
	if key ~= nil then
		removeTarget(sig, key, owner, keys, target)
	else
		for k in pairs(keys) do removeTarget(sig, k, owner, keys, target) end
	end
end

function Signal.RemoveOwner(sig, owner)
	local keys = sig.owners[owner]
	if not keys then return end
	for key in pairs(keys) do unlink(sig, key, owner, keys) end
	sig.owners[owner] = nil
end

function Signal.Count(sig, owner)
	local keys = sig.owners[owner]
	local n = 0
	if keys then
		for _, entry in pairs(keys) do
			if type(entry) == "table" then
				n = n + entry.count + (entry.main and 1 or 0)
			else
				n = n + 1
			end
		end
	end
	return n
end
