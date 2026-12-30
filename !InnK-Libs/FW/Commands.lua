local _, ns = ...
if ns.legacy then return end

local pcall, format, date, min = pcall, string.format, date, math.min
local strmatch, strlower = string.match, string.lower
local Modules, Log, Fault = ns.Modules, ns.Log, ns.Fault
local Print = ns.Print
local L = ns.L

local Commands = {}
ns.Commands = Commands

local subs, order = {}, {}

function Commands.Add(name, fn, usage)
	if not subs[name] then order[#order + 1] = name end
	subs[name] = { fn = fn, usage = usage }
end

local STATUS = {
	ENABLED = { "33dd55", L["enabled"] },
	DISABLED = { "999999", L["disabled"] },
	WAITING = { "ffcc33", L["waiting"] },
	FAILED = { "ff4444", L["failed"] },
	UNSUPPORTED = { "777777", L["unsupported"] },
}

local function line(text)
	DEFAULT_CHAT_FRAME:AddMessage("  " .. text)
end

Commands.Add("modules", function()
	local list = Modules.list
	if #list == 0 then
		Print(L["no modules registered"])
		return
	end
	Print(format(L["modules: %d"], #list))
	for i = 1, #list do
		local m = list[i]
		local k = m._k
		local s = STATUS[k.status]
		local text = format("|cff%s%s|r  %s", s[1], s[2], m.id)
		if k.reason then text = text .. " - " .. k.reason end
		line(text)
	end
end, L["modules - list of modules"])

local function toggle(id, on)
	local ok, err = Modules.SetWanted(id, on)
	Print(ok and format(on and L["%s: turning on"] or L["%s: turning off"], id) or err)
end

Commands.Add("on", function(id) toggle(id, true) end, L["on <id> - turn a module on"])
Commands.Add("off", function(id) toggle(id, false) end, L["off <id> - turn a module off"])

Commands.Add("retry", function(id)
	local ok, err = Modules.Retry(id)
	Print(ok and format(L["%s: trying again"], id) or err)
end, L["retry <id> - try again after a failure"])

Commands.Add("log", function()
	Log.Each(function(t, id, level, text)
		line(format("%s %s [%s] %s", date("%H:%M:%S", t), level, id, text))
	end, 20)
end, L["log - last log records"])

Commands.Add("trim", function()
	if InCombatLockdown() then
		Print(L["not available in combat"])
		return
	end
	local list = Modules.list
	for i = 1, #list do
		local m = list[i]
		if m.active and m.OnTrim then
			local ok, err = pcall(m.OnTrim, m)
			if not ok then Fault(m, err) end
		end
	end
	Print(L["caches trimmed"])
end, L["trim - let modules drop their caches"])

Commands.Add("prof", function(arg)
	local Prof = ns.Prof
	if arg == "on" then
		Prof.Enable()
		Print(L["the profiler is on"])
	elseif arg == "off" then
		Prof.Disable()
		Print(L["the profiler is off"])
	elseif arg == "report" and Prof.report then
		Prof.report()
	else
		local rows, elapsed = Prof.Report()
		Print(format(L["CPU by module over %.0f s, the profiler is %s"], elapsed / 1000, Prof.on and L["on"] or L["off"]))
		for i = 1, min(#rows, 15) do
			local r = rows[i]
			local text = format("%9.2f ms  %7d  %s", r.ms, r.calls, r.id)
			if r.combat > 0 then text = text .. format(L[", in combat %.2f ms"], r.combat) end
			line(text)
		end
	end
end, L["prof [on|off] - CPU by module"])

Commands.Add("comm", function() return ns.Comm.Diag() end, L["comm - network diagnostics"])
Commands.Add("settings", function() return ns.UI.OpenSystem() end, L["settings - open the InnKFW window"])

ns.Slash.Add(ns.Owner("InnKFW.Commands"), "innkfw", function(msg)
	local name, rest = strmatch(msg or "", "^%s*(%S*)%s*(.-)%s*$")
	name = strlower(name)
	if name == "" then
		if ns.UI.OpenSystem() then return end
		name = "modules"
	end
	local sub = subs[name]
	if sub then return sub.fn(rest) end
	Print(L["commands:"])
	for i = 1, #order do line("/innkfw " .. subs[order[i]].usage) end
end)
