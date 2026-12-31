local _, ns = ...
if ns.legacy then return end

local type, error, format, strfind = type, error, string.format, string.find
local L = ns.L

local UI = { both = true, legacy = true, dfui = true }

local function fail(id, what)
	error(format("InnKFW:Module(%s): %s", tostring(id), what), 4)
end

local function ids(id, field, value, uses)
	local out = {}
	if value == nil then return out end
	if type(value) ~= "table" then fail(id, format(L["%s must be a list of ids"], field)) end
	for i = 1, #value do
		local dep = value[i]
		if type(dep) ~= "string" then fail(id, format(L["%s must be a list of ids"], field)) end
		out[i] = dep
		uses[dep] = true
	end
	return out
end

function ns.Modules.Normalize(id, man)
	if type(id) ~= "string" or not strfind(id, "^[%w_]+%.[%w_.]+$") then
		fail(id, L["id must look like Addon.Name"])
	end
	man = man or {}
	if type(man) ~= "table" then fail(id, L["manifest must be a table"]) end
	local ui = man.ui or "both"
	if not UI[ui] then fail(id, L["ui must be both, legacy or dfui"]) end
	if man.namespace ~= nil and type(man.namespace) ~= "boolean" then
		fail(id, L["namespace must be a boolean"])
	end
	if man.namespace == false and (man.defaults ~= nil or man.schema ~= nil or man.migrate ~= nil) then
		fail(id, L["namespace=false cannot be combined with defaults, schema or migrate"])
	end
	local schema = man.schema or 1
	if not ns.Store.ValidSchema(nil, schema) then fail(id, L["schema must be a number"]) end

	local uses = {}
	return {
		requires = ids(id, "requires", man.requires, uses),
		optional = ids(id, "optional", man.optional, uses),
		uses = uses,
		ui = ui,
		default = man.default ~= false,
		secure = man.secure and true or false,
		service = man.service and true or false,
		namespace = man.namespace ~= false,
		schema = schema,
		migrate = man.migrate,
		defaults = man.defaults,
		title = man.title or id,
	}
end
