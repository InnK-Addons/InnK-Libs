local _, ns = ...
if ns.legacy then return end

local pcall, format, debugprofilestop = pcall, string.format, debugprofilestop
local Modules = ns.Modules
local byId = Modules.byId
local Bus, Log, Fault, Store = ns.Bus, ns.Log, ns.Fault, ns.Store
local L = ns.L

local releasers, nrel = {}, 0
local frames
Modules.releasers = releasers

function Modules.AddReleaser(name, release, count)
	nrel = nrel + 1
	releasers[nrel] = { name = name, release = release, count = count }
end

function Modules.SetFrameReleaser(name, release, count)
	frames = { name = name, release = release, count = count }
end

function Modules.Release(m, storm)
	for i = 1, nrel do
		if not (storm and releasers[i].name == "onrelease") then releasers[i].release(m) end
	end
	if not storm then frames.release(m) end
end

function Modules.Resources(m)
	local out, total = {}, 0
	for i = 1, nrel + 1 do
		local r = releasers[i] or frames
		local n = r.count(m)
		out[r.name] = n
		total = total + n
	end
	return out, total
end

local function notify(m, up)
	local soft = m._k.softDependents
	for i = 1, #soft do
		local d = soft[i]
		local fn = d._k.status == "ENABLED" and d.OnDependency
		if fn then
			local ok, err = pcall(fn, d, m.id, up)
			if not ok then Fault(d, err) end
		end
	end
end

local function fail(m, err)
	m._k.failed = ns.Errors.Text(err)
	Fault(m, m._k.failed)
	Modules.MarkDirty()
	return false
end

function Modules.Enable(m)
	local k = m._k
	local t0 = debugprofilestop()
	if k.attach then
		local ok, attached, err = pcall(Store.Attach, m)
		if not ok then return fail(m, attached) end
		if not attached then return fail(m, err) end
		k.attach = nil
	end
	if k.rebuild then ns.Pool.DropOwner(m) end

	m.state = {}
	m.active = true
	local fn = m.OnEnable
	if fn then
		local ok, err = pcall(fn, m)
		if not ok then
			m.active = false
			Modules.Release(m)
			return fail(m, err)
		end
	end
	k.status = "ENABLED"
	notify(m, true)
	Bus.Emit("InnKFW.ModuleUp", m.id)
	local _, total = Modules.Resources(m)
	Log.Add(m, "info", format(L["enabled in %.1f ms, resources: %d"], debugprofilestop() - t0, total))
	return true
end

function Modules.Disable(m)
	local k = m._k
	notify(m, false)
	m.active = false
	local fn = m.OnDisable
	if fn then
		local ok, err = pcall(fn, m)
		if not ok then Fault(m, err) end
	end
	Modules.Release(m)
	k.status = "DISABLED"
	if k.storm then
		k.failed, k.storm = k.storm, nil
	end
	Bus.Emit("InnKFW.ModuleDown", m.id)
end

ns.Errors.onStorm = function(m, err)
	local k = m._k
	if not k or k.status ~= "ENABLED" or k.storm then return end
	m.active = false
	Modules.Release(m, true)
	k.storm = format(L["error storm: %s"], err)
	Log.Add(m, "error", k.storm)
	Modules.MarkDirty()
end

function Modules.SetWanted(id, on)
	local m = byId[id]
	if not m then return false, format(L["no module %s"], id) end
	local k = m._k
	if k.man.service then return false, L["a service is enabled by demand, not by hand"] end
	if k.man.context then return false, L["a context turns on by itself"] end
	if not k.addon.ready then return false, L["the addon is not loaded yet"] end
	local before = Store.GetWanted(m)
	on = not not on
	Store.SetWanted(m, on)
	Modules.MarkDirty()
	if before ~= on then Bus.Emit("InnKFW.WantedChanged", id, on) end
	return true
end

function Modules.Retry(id)
	local m = byId[id]
	if not m then return false, format(L["no module %s"], id) end
	local k = m._k
	k.failed, k.attach = nil, true
	Modules.MarkDirty()
	return true
end

function Modules.Restart(id, rebuild)
	local m = byId[id]
	if not m then return false, format(L["no module %s"], id) end
	local k = m._k
	k.failed = nil
	k.restart, k.rebuild = true, rebuild or k.rebuild
	Modules.MarkDirty()
	return true
end

function Modules.Get(id)
	local m = byId[id]
	if not m then return nil end
	local k = m._k
	local man = k.man
	local resources, total = Modules.Resources(m)
	return {
		id = id,
		title = man.title,
		addon = k.addon.id,
		file = k.file,
		status = k.status,
		reason = k.reason,
		wanted = not man.service and not man.context and k.addon.ready and Store.GetWanted(m) or false,
		service = man.service,
		context = man.context or false,
		secure = man.secure,
		requires = man.requires,
		optional = man.optional,
		resources = resources,
		total = total,
		errors = ns.Errors.Total(m),
	}
end

function Modules.List()
	local list = Modules.list
	local out = {}
	for i = 1, #list do out[i] = list[i].id end
	return out
end
