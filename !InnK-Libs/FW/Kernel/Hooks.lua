local _, ns = ...
if ns.legacy then return end

local type, error, format, hooksecurefunc = type, error, string.format, hooksecurefunc
local Signal = ns.Signal
local L = ns.L

local Hooks = { installed = 0 }
ns.Hooks = Hooks

ns.hooked = { funcs = {}, scripts = {} }
local hooked = ns.hooked

local sig = Signal.New()
local lists = sig.lists
Hooks.sig = sig
Hooks.fire = Signal.Fire

local function slotFor(reg, target, name)
	local t = reg[target]
	if not t then
		t = {}
		reg[target] = t
	end
	local slot = t[name]
	if slot then return slot end
	slot = { name = name }
	t[name] = slot
	Hooks.installed = Hooks.installed + 1
	return slot, function(...)
		if lists[slot] then return Hooks.fire(lists, slot, ...) end
	end
end

function Hooks.Add(owner, target, name, h)
	if type(target) == "string" then target, name, h = _G, target, name end
	if type(target) ~= "table" or type(target[name]) ~= "function" then
		error(format(L["nothing to hook: %s"], tostring(name)), 3)
	end
	local slot, body = slotFor(hooked.funcs, target, name)
	if body then
		if target == _G then hooksecurefunc(name, body) else hooksecurefunc(target, name, body) end
	end
	Signal.Add(sig, slot, owner, h)
end

function Hooks.AddScript(owner, frame, script, h)
	if type(frame) ~= "table" or not frame.HasScript or not frame:HasScript(script) then
		error(format(L["nothing to hook: %s"], tostring(script)), 3)
	end
	local slot, body = slotFor(hooked.scripts, frame, script)
	if body then frame:HookScript(script, body) end
	Signal.Add(sig, slot, owner, h)
end

function Hooks.RemoveOwner(owner)
	Signal.RemoveOwner(sig, owner)
end

function Hooks.Count(owner)
	return Signal.Count(sig, owner)
end
