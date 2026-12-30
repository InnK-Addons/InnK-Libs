local _, ns = ...
if ns.legacy then return end
local Options = {}
ns.Options = Options

function Options.Load()
	local pairs, sort, concat, format, date = pairs, table.sort, table.concat, string.format, date
	local Modules, Store = ns.Modules, ns.Store
	local L = ns.L
	local UI = ns.UI

	local M = Modules.New("InnKFW.Options", { requires = { "InnKFW.UI" }, title = L["System window"] })
	Options.module = M

	local sheet = UI.Sheet("InnKFW", { extends = "flat", vars = { accent = "#66ccff", onAccent = "#0b1a24" } })

	local STATUS = {
		ENABLED = { "ok", L["enabled"] },
		DISABLED = { "dim", L["disabled"] },
		WAITING = { "warn", L["waiting"] },
		FAILED = { "danger", L["failed"] },
		UNSUPPORTED = { "faint", L["unsupported"] },
	}

	local function ids(list)
		local out = {}
		for i = 1, #list do out[i] = list[i].id or list[i] end
		return #out > 0 and concat(out, ", ") or L["none"]
	end

	local function about(el)
		local m = el.module
		if not m then return nil end
		local k = m._k
		local text = format("%s\n%s\n%s\n%s", m.id, format(L["requires: %s"], ids(k.man.requires)),
			format(L["optional: %s"], ids(k.man.optional)), format(L["needed by: %s"], ids(k.dependents or {})))
		if k.reason then text = text .. "\n|cffffcc33" .. k.reason .. "|r" end
		return text
	end

	local function want(m, on)
		local ok, err = Modules.SetWanted(m.id, on)
		if not ok then ns.Print(err) end
		M:NextFrame("refresh", "Refresh")
	end

	function Options.Toggle(m, on)
		local down = not on and Options.Cascade(m) or {}
		if #down == 0 then return want(m, on) end
		M:UI():Dialog({
			title = m.title or m.id,
			text = format(L["These modules depend on it and will turn off too:\n%s"], concat(down, "\n")),
			buttons = {
				{ text = L["Cancel"] },
				{ text = L["Turn off"], class = "danger", onClick = function() want(m, false) end },
			},
			onClose = "Refresh",
		})
	end

	sheet:Component("AddonRow", {
		build = function()
			return { "row", class = "listrow", { "text", id = "title", grow = 1 }, { "text", id = "count", class = "dim" }, { "text", id = "version", class = "faint", minWidth = 60, textAlign = "right" } }
		end,
		update = function(el, item)
			el.refs.title:SetText(item.title)
			el.refs.count:SetText(format(L["modules on: %d of %d"], item.on, item.total))
			el.refs.version:SetText(item.version or "")
		end,
	})

	sheet:Component("HeaderRow", {
		build = function() return { "row", pad = { 0, 8 }, { "text", id = "title", class = "small faint" } } end,
		update = function(el, item) el.refs.title:SetText(item.header) end,
	})

	sheet:Component("ModuleRow", {
		build = function()
			return {
				"row", class = "listrow", tooltip = about,
				{ "toggle", id = "sw",
					get = function(t) local m = t.parent.module return m and Store.GetWanted(m) end,
					set = function(t, on) Options.Toggle(t.parent.module, on) end },
				{ "text", id = "title", grow = 1 },
				{ "text", id = "cpu", class = "faint small" },
				{ "text", id = "status", class = "small" },
			}
		end,
		update = function(el, m)
			local k, refs = m._k, el.refs
			local man = k.man
			el.module = m
			refs.title:SetText((m.title or m.id) .. (man.service and "  |cff888888" .. L["service"] .. "|r" or ""))
			local s = STATUS[k.status] or STATUS.DISABLED
			refs.status:SetClass("small " .. s[1])
			refs.status:SetText(k.reason and s[2] .. ": " .. k.reason or s[2])
			local ms = Options.cpu and Options.cpu[m.id]
			refs.cpu:SetText(ms and format("%.1f ms", ms) or "")
			if man.service or not k.addon.ready then refs.sw:Hide() else refs.sw:Show() end
			refs.sw:Refresh()
		end,
	})

	sheet:Component("LogRow", {
		build = function() return { "row", class = "listrow", { "text", id = "line", class = "small", grow = 1, tooltip = true } } end,
		update = function(el, item) el.refs.line:SetText(item) end,
	})

	local function rowKind(item)
		return item.header and "HeaderRow" or "ModuleRow"
	end

	local function addons()
		local out = {}
		for id, addon in pairs(ns.Addons.byId) do
			if addon.ready then
				local on = 0
				for i = 1, #addon.modules do
					if addon.modules[i]._k.status == "ENABLED" then on = on + 1 end
				end
				out[#out + 1] = { id = id, title = addon.pub.title or id, version = addon.pub.version, on = on, total = #addon.modules }
			end
		end
		sort(out, function(a, b) return a.title < b.title end)
		return out
	end

	local function modules()
		local groups, names = {}, {}
		local list = Modules.list
		for i = 1, #list do
			local m = list[i]
			local k = m._k
			if m ~= M and not k.man.context then
				local id = k.addon.id
				local g = groups[id]
				if not g then
					g = {}
					groups[id] = g
					names[#names + 1] = id
				end
				g[#g + 1] = m
			end
		end
		sort(names)
		local out = {}
		for i = 1, #names do
			local g = groups[names[i]]
			out[#out + 1] = { header = ns.Addons.byId[names[i]].pub.title or names[i] }
			sort(g, function(a, b) return a.id < b.id end)
			for j = 1, #g do out[#out + 1] = g[j] end
		end
		return out
	end

	local function log()
		local out = {}
		ns.Log.Each(function(t, id, level, text)
			out[#out + 1] = format("%s %s [%s] %s", date("%H:%M:%S", t), level, id, text)
		end, 200)
		return out
	end

	local TABS = { { "addons", L["Addons"] }, { "modules", L["Modules"] }, { "diag", L["Diagnostics"] } }

	local TREE = {
		"column", gap = 8,
		{ "row", gap = 8,
			{ "tabs", id = "tabs", items = TABS,
				get = function() return Options.tab or "addons" end,
				set = function(_, v) Options.tab = v M:Refresh() end },
			{ "block", grow = 1 },
			{ "text", id = "core", class = "small dim" } },
		{ "list", id = "addons", grow = 1, rowHeight = 28, row = "AddonRow", empty = L["no addons on the core yet"] },
		{ "list", id = "modules", grow = 1, rowHeight = 28, row = rowKind, hidden = true },
		{ "column", id = "diag", grow = 1, gap = 6, hidden = true,
			{ "row", gap = 6,
				{ "button", id = "prof", onClick = function()
					if ns.Prof.on then ns.Prof.Disable() else ns.Prof.Enable() end
					M:Refresh()
				end },
				{ "button", text = L["Network to chat"], onClick = function() ns.Comm.Diag() end },
				{ "button", text = L["Move blocks"], onClick = function()
					if ns.Movers.open then ns.Movers.Close() else ns.Movers.Open() end
				end },
				{ "block", grow = 1 },
				{ "check", id = "button", text = L["Minimap button"],
					get = function() return not UI.module.db.profile.minimap.hide end,
					set = function(_, on) UI.MinimapShown("InnKFW", on) end } },
			{ "list", id = "log", grow = 1, rowHeight = 20, row = "LogRow", empty = L["the log is empty"] } },
	}

	local function window()
		return M:UI():Window("system", {
			title = "InnK-FW", width = 640, height = 460, resizable = true, scalable = true, minWidth = 480, minHeight = 320,
			save = UI.module.db.profile.window, onShow = "Start", onHide = "Stop",
		}, TREE)
	end

	function M:Refresh()
		local win = window()
		if not win:IsShown() then return end
		local refs, tab = win.refs, Options.tab or "addons"
		refs.tabs:Refresh()
		local core = format(L["core %s, API %s"], ns.version or "?", tostring(ns.api))
		local newer = ns.Peers and ns.Peers.told
		if newer then core = core .. "  |cffffcc33" .. format(L["newer seen: %s"], newer) .. "|r" end
		refs.core:SetText(core)
		for id, el in pairs({ addons = refs.addons, modules = refs.modules, diag = refs.diag }) do
			if id == tab then el:Show() else el:Hide() end
		end
		if tab == "addons" then
			refs.addons:SetData(addons())
		elseif tab == "modules" then
			Options.cpu = nil
			if ns.Prof.on then
				Options.cpu = {}
				local report = ns.Prof.Report()
				for i = 1, #report do Options.cpu[report[i].id] = report[i].ms end
			end
			refs.modules:SetData(modules())
		else
			refs.prof:SetText(ns.Prof.on and L["Profiler: on"] or L["Profiler: off"])
			refs.button:Refresh()
			refs.log:SetData(log())
		end
		if ns.Prof.on and tab == "modules" then
			self:Timer("tick", 1, "Refresh")
		else
			self:Cancel("tick")
		end
	end

	function M:Start()
		ns.Scheduler.frame:Show()
		self:Listen("InnKFW.ModuleUp", "OnModules")
		self:Listen("InnKFW.ModuleDown", "OnModules")
		self:Refresh()
	end

	function M:Stop()
		self:Cancel("tick")
		self:Unlisten("InnKFW.ModuleUp")
		self:Unlisten("InnKFW.ModuleDown")
		ns.Coalesce.RemoveOwner(self)
		if not ns.Addons.hasConsumers then ns.Scheduler.frame:Hide() end
	end

	function M:OnModules(_, id)
		if id ~= self.id then self:NextFrame("refresh", "Refresh") end
	end

	function Options.Open(tab)
		if not M.active then return false end
		if tab then Options.tab = tab end
		local win = window()
		if win:IsShown() then
			M:Refresh()
		else
			win:Show()
		end
		return true
	end
end
