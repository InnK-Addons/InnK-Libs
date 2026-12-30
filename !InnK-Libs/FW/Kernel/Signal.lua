local _, ns = ...
if ns.legacy then return end

local pcall, type, pairs, error = pcall, type, pairs, error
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

function Signal.Add(sig, key, owner, h)
	if type(h) == "string" then
		local name = h
		h = function(...) return owner[name](owner, ...) end
	elseif type(h) ~= "function" then
		error(L["handler must be a function or a method name"], 3)
	end

	local old = sig.lists[key]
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
	sig.lists[key] = new

	local keys = sig.owners[owner]
	if not keys then
		keys = {}
		sig.owners[owner] = keys
	end
	keys[key] = true
	if not old and sig.onFirst then sig.onFirst(key) end
end

function Signal.Remove(sig, key, owner)
	local keys = sig.owners[owner]
	if not (keys and keys[key]) then return end
	keys[key] = nil

	local old = sig.lists[key]
	if #old == 2 then
		sig.lists[key] = nil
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
	sig.lists[key] = new
end

function Signal.RemoveOwner(sig, owner)
	local keys = sig.owners[owner]
	if not keys then return end
	for key in pairs(keys) do Signal.Remove(sig, key, owner) end
	sig.owners[owner] = nil
end

function Signal.Count(sig, owner)
	local keys = sig.owners[owner]
	local n = 0
	if keys then
		for _ in pairs(keys) do n = n + 1 end
	end
	return n
end
