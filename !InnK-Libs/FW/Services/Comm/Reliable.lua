local ns = select(2, ...) or InnKFW._ns
if ns.legacy then return end

local pairs, next, wipe, sort, random = pairs, next, wipe, table.sort, math.random
local gsub, strmatch, GetTime = string.gsub, string.match, GetTime

local Comm = ns.Comm
local cfg, out, peers, sentAt = Comm.cfg, Comm.out, Comm.peers, Comm.sentAt
local Bump = Comm.Bump

local ALL, LIST, NOPORT = 0, 1, 2


function Comm.Verified(asm)
	if asm.flags % 4 < 2 then return end
	local peer = asm.peer
	local key = asm.id * 4294967296 + asm.adler
	local i = peer.ri % 32 + 1
	local old = peer.ring[i]
	if old then peer.done[old] = nil end
	peer.ring[i], peer.done[key], peer.ri = key, true, i
	if asm.dist == "WHISPER" then Comm.Control("A", "WHISPER", asm.sender, asm.id, 0) end
end

function Comm.Corrupt(asm)
	Bump("adler")
	if asm.flags % 4 < 2 then return end
	local function ask()
		Bump("nackOut")
		Comm.Control("N", "WHISPER", asm.sender, asm.id, ALL)
	end
	if asm.dist == "WHISPER" then return ask() end
	Comm.module:After(0.2 + random() * 0.8, ask)
end

function Comm.Expire(asm)
	if asm.closed then return end
	local flags = asm.flags
	if (not flags or flags % 4 >= 2) and asm.rounds < cfg.rounds then
		asm.rounds = asm.rounds + 1
		Bump("nackOut")
		Comm.module:Timer(asm, asm.ttl, asm.onTTL)
		local holes = Comm.Holes(asm.parts, asm.total, cfg.chunk - Comm.overhead)
		return Comm.Control("N", "WHISPER", asm.sender, asm.id, holes and LIST or ALL, holes)
	end
	Bump("expired")
	return Comm.Drop(asm)
end

function Comm.OnCancel(sender, id)
	local peer = peers[sender]
	local asm = peer and peer.asm[id]
	if not asm then return end
	Bump("cancelled")
	Comm.Ignore(peer, id, asm.adler, GetTime())
	return Comm.Drop(asm)
end


local function trimKept()
	while Comm.kept > cfg.maxKept do
		local oldest
		for _, msg in pairs(out) do
			if msg.keptBytes and not msg.busy and (not oldest or msg.keptAt < oldest.keptAt) then oldest = msg end
		end
		if not oldest then return end
		Comm.Finish(oldest, true)
	end
end

function Comm.WaitOver(msg)
	if msg.dist ~= "WHISPER" then return Comm.Finish(msg, true) end
	if msg.tries >= cfg.tries then return Comm.Finish(msg, false, "timeout") end
	msg.tries = msg.tries + 1
	Bump("resent", msg.total)
	return Comm.StartPass(msg, nil, msg.dist, msg.target)
end

function Comm.PassDone(msg)
	msg.busy = nil
	Comm.FreeSlot(msg)
	if not msg.reliable then return Comm.Finish(msg, true) end
	msg.onWait = msg.onWait or function() return Comm.WaitOver(msg) end
	local M = Comm.module
	if msg.dist == "WHISPER" then
		M:Timer(msg, cfg.ackWait, msg.onWait)
	else
		Comm.Report(msg, true)
		if msg.dead then return end
		if not msg.keptBytes then
			msg.keptBytes, msg.keptAt = msg.bytes, GetTime()
			Comm.kept = Comm.kept + msg.bytes
			trimKept()
			if msg.dead then return end
		end
		M:Timer(msg, cfg.retain, msg.onWait)
	end
	if msg.wantAll or next(msg.want) then return Comm.Repair(msg) end
end

function Comm.OnAck(sender, id)
	local msg = out[id]
	if not (msg and msg.reliable and msg.dist == "WHISPER" and sender == msg.target) then return end
	Bump("ackIn")
	return Comm.Finish(msg, true)
end

local function want(msg, seq)
	if msg.busy and not msg.q and seq >= msg.qi then return end
	msg.want[seq] = true
end

function Comm.OnNack(sender, id, code, text)
	local msg = out[id]
	if not (msg and msg.reliable and msg.chunks) then return end
	local whisper = msg.dist == "WHISPER"
	if whisper and sender ~= msg.target then return end
	Bump("nackIn")
	if code == NOPORT then
		if whisper then return Comm.Finish(msg, false, "noport") end
		return
	elseif code == LIST then
		Comm.EachHole(text, 9, msg.total, want, msg)
	else
		msg.wantAll = true
	end
	if whisper then return Comm.Repair(msg) end

	local askers = msg.askers
	if not askers then
		askers = {}
		msg.askers, msg.nAskers = askers, 0
	end
	if not askers[sender] then
		askers[sender] = true
		msg.nAskers, msg.asker = msg.nAskers + 1, sender
	end
	if not msg.gathering then
		msg.gathering = true
		msg.onGather = msg.onGather or function() return Comm.Repair(msg) end
		Comm.module:Timer(msg.want, cfg.gather, msg.onGather)
	end
end

function Comm.Repair(msg)
	msg.gathering = nil
	if msg.dead or msg.busy or msg.waiting then return end
	local all = msg.wantAll
	if not all and not next(msg.want) then return end
	local whisper = msg.dist == "WHISPER"
	local dist, target = msg.dist, msg.target
	if not whisper and msg.nAskers == 1 then dist, target = "WHISPER", msg.asker end

	local q
	if not all and msg.tries < cfg.tries then
		q = {}
		for seq in pairs(msg.want) do q[#q + 1] = seq end
		sort(q)
	end
	wipe(msg.want)
	msg.wantAll = nil
	if msg.askers then
		wipe(msg.askers)
		msg.nAskers = 0
	end
	if msg.tries >= cfg.tries then
		if whisper then return Comm.Finish(msg, false, all and "corrupt" or "lost") end
		return
	end
	msg.tries = msg.tries + 1
	Bump("resent", q and #q or msg.total)
	Comm.module:Cancel(msg)
	return Comm.StartPass(msg, q, dist, target)
end


local NOT_FOUND = "^" .. gsub(gsub(ERR_CHAT_PLAYER_NOT_FOUND_S, "[%^%$%(%)%.%[%]%*%+%-%?%%]", "%%%0"), "%%%%s", "(.+)") .. "$"

local function onSystem(_, text)
	local name = strmatch(text, NOT_FOUND)
	if not (name and sentAt[name]) then return end
	for _, msg in pairs(out) do
		if msg.target == name and msg.dist == "WHISPER" then Comm.Finish(msg, false, "offline") end
	end
end

local function hideNotFound(_, text)
	local name = strmatch(text, NOT_FOUND)
	local at = name and sentAt[name]
	return at ~= nil and GetTime() - at < 10
end

function Comm.WatchOffline(m)
	m:On("CHAT_MSG_SYSTEM", onSystem)
	m:ChatFilter("CHAT_MSG_SYSTEM", hideNotFound)
end
