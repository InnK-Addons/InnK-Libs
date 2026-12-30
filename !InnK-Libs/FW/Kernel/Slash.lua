local _, ns = ...
if ns.legacy then return end

local pairs, error = pairs, error
local format, strlower, strupper = string.format, string.lower, string.upper
local Scheduler = ns.Scheduler
local L = ns.L

local Slash = {}
ns.Slash = Slash

local cmds = {}

local function dispatch(cmd, msg, box)
	local c = cmds[cmd]
	local owner, h = c.owner, c.h
	if not (owner and owner.active) then
		ns.Print(format(L["/%s: the module is disabled"], cmd))
		return
	end
	Scheduler.call(owner, h, msg, box)
end

function Slash.Add(owner, cmd, h)
	cmd = strlower(cmd)
	local c = cmds[cmd]
	if not c then
		c = {}
		cmds[cmd] = c
		local name = "INNKFW_" .. strupper(cmd)
		_G["SLASH_" .. name .. "1"] = "/" .. cmd
		SlashCmdList[name] = function(msg, box) return dispatch(cmd, msg, box) end
	elseif c.owner and c.owner ~= owner and c.owner.active then
		error(format(L["/%s is taken by %s"], cmd, c.owner.id), 3)
	end
	c.owner, c.h = owner, h
end

function Slash.RemoveOwner(owner)
	for _, c in pairs(cmds) do
		if c.owner == owner then c.owner, c.h = nil, nil end
	end
end

function Slash.Count(owner)
	local n = 0
	for _, c in pairs(cmds) do
		if c.owner == owner then n = n + 1 end
	end
	return n
end
