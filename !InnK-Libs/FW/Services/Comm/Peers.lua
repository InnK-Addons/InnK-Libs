local ns = select(2, ...) or InnKFW._ns
if ns.legacy then return end

local type, pairs, wipe, format = type, pairs, wipe, string.format
local sort, concat, random, strfind = table.sort, table.concat, math.random, string.find
local GetTime, IsInGuild = GetTime, IsInGuild
local Modules = ns.Modules
local Compare = ns.Util.SemverCompare
local L = ns.L

local Comm = ns.Comm

local PORT = "InnKFW.H"
local REPLY_LO, REPLY_HI, FRESH = 1, 6, 10
local HELLO_DELAY, HELLO_GAP, ASK_GAP = 3, 60, 60
local MAX_KNOWN, MAX_LISTS, MAX_PORTS = 2000, 200, 64
local GROUP = { RAID = true, PARTY = true, INSTANCE_CHAT = true }

local Peers = ns.Peers or { known = {}, lists = {}, asked = {}, sentAt = {}, count = 0, nlists = 0 }
ns.Peers = Peers
local known, lists, asked, sentAt = Peers.known, Peers.lists, Peers.asked, Peers.sentAt

local M = Modules.New("InnKFW.Peers", {
	service = true,
	requires = { "InnKFW.Comm" },
	title = L["Peers"],
})
Peers.module = M

local function mine()
	local names, n, list = {}, 0, {}
	for port in pairs(Comm.sig.lists) do
		n = n + 1
		names[n] = port
	end
	sort(names)
	for i = 1, n do
		local port = names[i]
		local ver = Comm.vers[port] or 1
		list[port] = ver
		names[i] = port .. "=" .. ver
	end
	return Comm.LD:Adler32(concat(names, ";")), list
end
Peers.Mine = mine

local function say(kind, dist, to)
	local hash = mine()
	if dist ~= "WHISPER" then
		Peers.hash = hash
		sentAt[dist] = GetTime()
	end
	M:Send(PORT, { kind, ns.version, hash }, dist, { to = to, prio = "BULK" })
end

local function validVersion(v)
	return type(v) == "string" and #v <= 24 and strfind(v, "^%d+%.%d+%.%d+[%w.-]*$") ~= nil
end

local function note(ver)
	if strfind(ver, "-", 1, true) and not strfind(ns.version, "-", 1, true) then return end
	if Peers.told and Compare(ver, Peers.told) <= 0 then return end
	Peers.told = ver
	ns.Print(format(L["a newer InnKFW core is out: %s (you have %s)"], ver, ns.version))
end

local function open(chan)
	if chan == "GUILD" then return IsInGuild() and true or false end
	return chan == Comm.GroupChannel()
end

local function seen(ver, chan)
	local cmp = Compare(ver, ns.version)
	if cmp > 0 then note(ver) end
	local pending, key = M.state.pending, "v:" .. chan
	if cmp >= 0 then
		pending[chan] = nil
		M:Cancel(key)
	elseif not pending[chan] and GetTime() - (sentAt[chan] or -1e9) >= FRESH then
		pending[chan] = true
		M:Timer(key, REPLY_LO + random() * (REPLY_HI - REPLY_LO), function()
			pending[chan] = nil
			if not open(chan) then return end
			sentAt[chan] = GetTime()
			M:Send(PORT, { "v", ns.version }, chan, { prio = "BULK" })
		end)
	end
end

local function remember(sender, ver, hash)
	local p = known[sender]
	if not p then
		if Peers.count >= MAX_KNOWN then
			wipe(known)
			Peers.count = 0
		end
		p = {}
		known[sender] = p
		Peers.count = Peers.count + 1
	end
	p.v, p.hash, p.t = ver, hash, GetTime()
end

local function learn(hash, list)
	if type(list) ~= "table" or lists[hash] then return end
	local clean, n = {}, 0
	for port, ver in pairs(list) do
		n = n + 1
		if n > MAX_PORTS or not Comm.ValidPort(port) or type(ver) ~= "number" then return end
		clean[port] = ver
	end
	if Peers.nlists >= MAX_LISTS then
		wipe(lists)
		Peers.nlists = 0
	end
	lists[hash] = clean
	Peers.nlists = Peers.nlists + 1
end

function M:OnEnable()
	local s = self.state
	s.pending, s.answered = {}, {}
	s.channel = Comm.GroupChannel()
	self:Recv(PORT, "OnHello")
	self:On("GROUP_ROSTER_UPDATE", "OnRoster")
	self:Every(600, function() wipe(asked) end)
	if s.channel and GetTime() - (Peers.helloAt or -1e9) > HELLO_GAP then self:Timer("hello", HELLO_DELAY, "Hello") end
	if not Peers.guildHello then self:Timer("guild", HELLO_DELAY, "HelloGuild") end
	Comm.onPorts = function()
		if M.active then M:Timer("ports", 5, "PortsChanged") end
	end
end

function M:OnDisable()
	Comm.onPorts = nil
end

function M:Hello()
	local chan = Comm.GroupChannel()
	if not chan then return end
	Peers.helloAt = GetTime()
	say("h", chan)
end

function M:HelloGuild()
	if Peers.guildHello or not IsInGuild() then return end
	Peers.guildHello = true
	say("h", "GUILD")
end

function M:OnRoster()
	local s = self.state
	local channel = Comm.GroupChannel()
	if channel == s.channel then return end
	s.channel = channel
	if channel then
		self:Timer("hello", HELLO_DELAY, "Hello")
	else
		self:Cancel("hello")
	end
end

function M:PortsChanged()
	if mine() == Peers.hash then return end
	local chan = Comm.GroupChannel()
	if chan then say("u", chan) end
end

function M:OnHello(v, sender, dist)
	if type(v) ~= "table" or sender == Comm.me then return end
	local kind, ver, hash = v[1], v[2], v[3]
	if kind == "q" then
		local answered, now = self.state.answered, GetTime()
		if dist ~= "WHISPER" or now - (answered[sender] or -1e9) < FRESH then return end
		answered[sender] = now
		local h, list = mine()
		self:Send(PORT, { "l", ns.version, h, list }, "WHISPER", { to = sender, prio = "BULK" })
		return
	end
	if not validVersion(ver) then return end
	if kind == "v" then
		if dist ~= "WHISPER" then seen(ver, dist) end
		return
	end
	if type(hash) ~= "number" then return end

	remember(sender, ver, hash)
	if kind == "l" then
		learn(hash, v[4])
	elseif kind == "h" and GROUP[dist] then
		self:Timer("r:" .. sender, REPLY_LO + random() * (REPLY_HI - REPLY_LO), function()
			say("r", "WHISPER", sender)
		end)
	end
	if dist ~= "WHISPER" then seen(ver, dist) end
	self:Emit("InnKFW.Peers", sender)
end

function Peers.Ask(name)
	if not M.active then return end
	local now = GetTime()
	if now - (asked[name] or -1e9) < ASK_GAP then return end
	asked[name] = now
	M:Send(PORT, { "q" }, "WHISPER", { to = name, prio = "BULK" })
end

function Peers.Has(name, port, minVer)
	local p = known[name]
	local list = p and lists[p.hash]
	if not list then
		Peers.Ask(name)
		return nil
	end
	local ver = list[port]
	return ver ~= nil and ver >= (minVer or 0)
end

function Peers.Version(name)
	local p = known[name]
	return p and p.v
end
