local _, ns = ...
if ns.legacy then return end

local Modules, Bus, Addons = ns.Modules, ns.Bus, ns.Addons

local pub = ns.pub

pub.api = ns.api
pub.version = ns.version
pub.Env = ns.Env
pub.Util = ns.Util
pub._ns = ns

function pub:Addon(id, opts)
	return Addons.New(id, opts)
end

function pub:Module(id, manifest)
	return Modules.New(id, manifest)
end

-- A transient condition is a context, not a saved module preference.
-- Only the creator receives the setter. The dependency starts closed.
function pub:Condition(id, title)
	if type(id) ~= "string" or not id:match("^@[%w_]+%.[%w_.]+$") or id:match("%.%.") or id:match("%.$") then
		error("InnKFW:Condition: expected @Addon.Name", 2)
	end
	if Modules.byId[id] then error("InnKFW:Condition: duplicate " .. id, 2) end
	local value = false
	local context = ns.Contexts.Define(id, title or id, {}, function() return value end)
	return function(ready)
		if type(ready) ~= "boolean" then error("InnKFW:Condition: expected boolean", 2) end
		if value == ready then return end
		value = ready
		if context._k.watching then ns.Contexts.Check(context) end
	end
end

function pub:GetWorldEntry()
	return Modules.GetWorldEntry()
end

function pub:Locale(id)
	return ns.Locale(id)
end

function pub:SetWanted(id, on)
	return Modules.SetWanted(id, on)
end

pub.Modules = {
	HasMethod = function(_, name) return type(Modules.proto[name]) == "function" end,
	Get = function(_, id) return Modules.Get(id) end,
	Restart = function(_, id) return Modules.Restart(id) end,
	List = function() return Modules.List() end,
}

pub.Bus = {
	Emit = function(_, topic, ...) return Bus.Emit(topic, ...) end,
	Set = function(_, topic, value) return Bus.Set(topic, value) end,
	Get = function(_, topic) return Bus.Get(topic) end,
}

pub.Pool = {
	Table = ns.Pool.Table,
	Release = ns.Pool.Release,
}

pub.CLEU = ns.CLEU.flags

pub.Comm = {
	Cancel = function(_, handle) return ns.Comm.Cancel(handle) end,
}

pub.Peers = {
	Has = function(_, name, port, minVer) return ns.Peers.Has(name, port, minVer) end,
	Version = function(_, name) return ns.Peers.Version(name) end,
}

local UI = ns.UI

pub.UI = {
	TimerBars = LibStub("InnK-FW-TimerBar"),
	Sheet = function(_, id, def) return UI.Sheet(id, def) end,
	Atlas = function(_, id, file, icons) return UI.Atlas(id, file, icons) end,
}

pub.Movers = {
	Open = function(_, addon, grid) return ns.Movers.Open(addon, grid) end,
	Close = function() return ns.Movers.Close() end,
}

pub.Profiles = {
	Export = function(_, id)
		local addon = Addons.byId[id]
		return addon and addon.ready and ns.Profiles.Export(addon) or nil
	end,
	Import = function(_, id, text)
		local addon = Addons.byId[id]
		if not (addon and addon.ready) then return nil end
		return ns.Profiles.Import(addon, text)
	end,
}

function pub:OpenSettings(tab)
	return UI.OpenSystem(tab)
end

InnKFW = pub
