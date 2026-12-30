local ns = select(2, ...) or InnKFW._ns
if ns.legacy then return end

local error, strfind, random, type, format = error, string.find, math.random, type, string.format
local GetTime, UnitName, wipe, pairs = GetTime, UnitName, wipe, pairs
local Signal, Modules = ns.Signal, ns.Modules
local L = ns.L

local PREFIX = "IFW1"

local Comm = ns.Comm or {}
ns.Comm = Comm
Comm.prefix = PREFIX
Comm.minChunk, Comm.maxChunk = 64, 254
Comm.overhead = #PREFIX + 8

local M = Modules.New("InnKFW.Comm", {
	service = true,
	title = L["Addon network"],
	defaults = { profile = { chunk = 250 } },
})
Comm.module = M

if not Comm.sig then
	Comm.cfg = {
		chunk = 250, window = 4, limit = 65536, block = 2048,
		ttl = 10, ackWait = 15, retain = 30, gather = 0.5, tries = 2, rounds = 2,
		flood = 100, floodBlock = 10, maxOpen = 4, maxBuf = 262144, maxKept = 262144,
	}
	Comm.stat = {}
	Comm.limits, Comm.vers = {}, {}
	Comm.out, Comm.peers = {}, {}
	Comm.sentAt, Comm.floodN, Comm.blocked = {}, {}, {}
	Comm.bufBytes, Comm.kept, Comm.floodT = 0, 0, 0
	Comm.nextId = random(0, 4095)
	Comm.sig = Signal.New(
		function() Comm.PortsChanged() end,
		function(port)
			Comm.limits[port], Comm.vers[port] = nil, nil
			Comm.PortsChanged()
		end)
	Modules.AddReleaser("comm",
		function(o)
			Signal.RemoveOwner(Comm.sig, o)
			Comm.CancelOwner(o)
		end,
		function(o) return Signal.Count(Comm.sig, o) + Comm.CountOwner(o) end)
end
local stat, lists = Comm.stat, Comm.sig.lists

function Comm.Bump(key, n)
	stat[key] = (stat[key] or 0) + (n or 1)
end

function Comm.PortsChanged()
	local onPorts = Comm.onPorts
	if onPorts then onPorts() end
end

function Comm.Listens(port)
	return lists[port] ~= nil
end

function Comm.realTransport(prio, text, dist, target, queue, cb, arg)
	if (dist == "INSTANCE_CHAT" and not IsInGroup(LE_PARTY_CATEGORY_INSTANCE))
		or (dist == "RAID" and not IsInRaid(LE_PARTY_CATEGORY_HOME))
		or (dist == "PARTY" and not IsInGroup(LE_PARTY_CATEGORY_HOME))
		or (dist == "GUILD" and not IsInGuild()) then
		return cb(arg, false)
	end
	ChatThrottleLib:SendAddonMessage(prio, PREFIX, text, dist, target, queue, cb, arg)
end
Comm.transport = Comm.transport or Comm.realTransport

ns.Prof.SetPoint("comm", function(fire) Comm.fire = fire or Signal.Fire end)

local function onAddon(_, prefix, text, dist, sender)
	if prefix ~= PREFIX then return end
	if not sender or sender == "" then return end
	if sender == Comm.me and dist ~= "WHISPER" then return end
	return Comm.OnChunk(text, dist, sender)
end

local function sweep()
	local now = GetTime()
	for name, peer in pairs(Comm.peers) do
		if peer.open == 0 and now - peer.last > 600 then
			Comm.peers[name] = nil
		else
			for id, till in pairs(peer.ignT) do
				if now >= till then peer.ign[id], peer.ignT[id] = nil, nil end
			end
		end
	end
	for name, till in pairs(Comm.blocked) do
		if now >= till then Comm.blocked[name] = nil end
	end
	for name, at in pairs(Comm.sentAt) do
		if now - at > 10 then Comm.sentAt[name] = nil end
	end
end

function M:OnEnable()
	local LD, LS = LibStub("LibDeflate", true), LibStub("LibSerialize", true)
	if not (LD and LS and LS.SerializeAsyncEx and LS.DeserializeAsync and ChatThrottleLib and ChatThrottleLib.SendAddonMessage) then
		error(L["LibDeflate, LibSerialize or ChatThrottleLib is missing or too old"], 0)
	end
	if strfind(LD:EncodeForWoWAddonChannel("\0|"), "[%z|]") then
		error(L["a foreign LibDeflate with another channel encoding is loaded"], 0)
	end
	if not IsAddonMessagePrefixRegistered(PREFIX) and not RegisterAddonMessagePrefix(PREFIX) then
		error(L["could not register the addon message prefix IFW1"], 0)
	end
	Comm.LD, Comm.LS = LD, LS
	Comm.me = UnitName("player")
	local chunk = self.db.profile.chunk
	if type(chunk) ~= "number" or chunk % 1 ~= 0 or not (chunk >= Comm.minChunk and chunk <= Comm.maxChunk) then chunk = 250 end
	Comm.cfg.chunk = chunk
	Comm.since, Comm.mark = GetTime(), nil
	wipe(stat)
	self:On("CHAT_MSG_ADDON", onAddon)
	self:Every(60, sweep)
	Comm.WatchOffline(self)
end

function M:OnDisable()
	for _, msg in pairs(Comm.out) do msg.dead = true end
	wipe(Comm.out)
	wipe(Comm.peers)
	wipe(Comm.floodN)
	wipe(Comm.blocked)
	wipe(Comm.sentAt)
	wipe(Comm.waiting)
	Comm.bufBytes, Comm.kept, Comm.passes = 0, 0, 0
end

local function check(self)
	if not self.active then error(L["resources can be registered only while the module is enabled"], 3) end
	if not (self._k.man.uses["InnKFW.Comm"] and M.active) then error(L["InnKFW.Comm must be listed in requires"], 3) end
end

function Modules.proto:Send(port, value, dist, opts)
	check(self)
	return Comm.Send(self, port, value, dist, opts)
end

function Modules.proto:Recv(port, h, opts)
	check(self)
	if not Comm.ValidPort(port) then error(L["a port is up to 16 characters: letters, digits, _ and ."], 2) end
	local limit, ver = opts and opts.limit or nil, opts and opts.ver or 1
	local list = lists[port]
	if list and not (#list == 2 and list[2] == self) and (Comm.limits[port] ~= limit or Comm.vers[port] ~= ver) then
		error(format(L["port %s is already listened by %s with another limit or ver"], port, list[2].id), 2)
	end
	Comm.limits[port], Comm.vers[port] = limit, ver
	Signal.Add(Comm.sig, port, self, h)
end
