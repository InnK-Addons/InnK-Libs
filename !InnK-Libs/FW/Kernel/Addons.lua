local _, ns = ...
if ns.legacy then return end

local pcall, type, error, format = pcall, type, error, string.format
local strmatch, tostring, tonumber = string.match, tostring, tonumber
local Events, Store = ns.Events, ns.Store
local L = ns.L

local Addons = {}
ns.Addons = Addons

local byId, pending = {}, {}
Addons.byId, Addons.pending = byId, pending

local function version(v)
	local major, minor = strmatch(tostring(v), "^(%d+)%.?(%d*)$")
	return tonumber(major), tonumber(minor) or 0
end

local function getDatabase(self)
	local rec = byId[self.id]
	if rec and rec.pub == self and rec.ready then return rec.db end
end

function Addons.New(id, opts)
	local rec = byId[id]
	if rec then return rec.pub end
	if type(id) ~= "string" or id == "" then error(L["InnKFW:Addon: id must be a string"], 3) end
	opts = opts or {}
	rec = {
		id = id,
		sv = opts.sv,
		wanted = opts.wanted or "account",
		profile = opts.profile or "shared",
		modules = {},
		pub = { id = id, title = opts.title or id, version = opts.version, GetDatabase = getDatabase },
	}
	if opts.api then
		local major, minor = version(opts.api)
		local mine, sub = version(ns.api)
		if not major or major > mine or (major == mine and minor > sub) then
			rec.unsupported = L["needs a newer core, update InnKFW"]
			ns.Print(format(L["%s needs a newer core, update InnKFW"], rec.pub.title))
		elseif major < mine and not ns.compatible[major] then
			rec.unsupported = L["written for an older core, update the addon"]
			ns.Print(format(L["%s is written for an older core, update the addon"], rec.pub.title))
		end
	end
	if id ~= "InnKFW" and not Addons.hasConsumers then
		Addons.hasConsumers = true
		ns.Scheduler.frame:Show()
	end
	byId[id] = rec
	pending[#pending + 1] = rec
	return rec.pub
end

function Addons.Bind(rec, folder, temp)
	rec.folder = folder
	-- Accept the first bundled builds which still stored the standalone key.
	local core = rec == byId.InnKFW and not temp
	if core and InnKLibsFWDB == nil then InnKLibsFWDB = InnKFWDB end
	local ok, err = pcall(Store.Open, rec, temp)
	if ok then
		if core then InnKFWDB = rec.db.sv end
		rec.ready = true
	else
		rec.unsupported = format(L["saved data failed to load: %s"], err)
		ns.Fault(ns.kernel, err)
	end
	local onReady = Addons.onReady
	if onReady then onReady(rec) end
end

Events.On(ns.Owner("InnKFW.Addons"), "ADDON_LOADED", function(_, folder)
	for i = 1, #pending do
		local rec = pending[i]
		pending[i] = nil
		Addons.Bind(rec, folder)
	end
end)

Addons.New("InnKFW", { sv = "InnKLibsFWDB", title = ns.name, version = ns.version })
