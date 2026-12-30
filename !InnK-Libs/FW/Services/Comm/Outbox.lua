local ns = select(2, ...) or InnKFW._ns
if ns.legacy then return end

local type, error, pairs, sub, ceil, max = type, error, pairs, string.sub, math.ceil, math.max
local GetTime, IsInRaid, IsInGroup = GetTime, IsInRaid, IsInGroup
local HOME, INSTANCE = LE_PARTY_CATEGORY_HOME, LE_PARTY_CATEGORY_INSTANCE
local Jobs, Scheduler = ns.Jobs, ns.Scheduler
local L = ns.L

local Comm = ns.Comm
local cfg, out, sentAt = Comm.cfg, Comm.out, Comm.sentAt
local Bump = Comm.Bump

local CHANNEL = { RAID = true, PARTY = true, GUILD = true, INSTANCE_CHAT = true }
local PRIO = { ALERT = true, NORMAL = true, BULK = true }
local RELIABLE = 2

function Comm.GroupChannel()
	if IsInGroup(INSTANCE) then return "INSTANCE_CHAT" end
	if IsInRaid(HOME) then return "RAID" end
	if IsInGroup(HOME) then return "PARTY" end
end

local function report(msg, ok, reason)
	if msg.reported then return end
	msg.reported = true
	local onDone, owner = msg.onDone, msg.owner
	if onDone and owner.active then Scheduler.call(owner, onDone, ok, reason) end
end

local waiting = Comm.waiting or {}
Comm.waiting, Comm.passes = waiting, Comm.passes or 0

local function free(msg)
	if not msg.slot then return end
	msg.slot = nil
	Comm.passes = Comm.passes - 1
	while waiting[1] and Comm.passes < cfg.maxOpen - 1 do
		local w = table.remove(waiting, 1)
		w[1].waiting = nil
		if not w[1].dead then Comm.StartPass(w[1], w[2], w[3], w[4]) end
	end
end
Comm.FreeSlot = free

local function finish(msg, ok, reason)
	if msg.dead then return end
	msg.dead = true
	out[msg.id] = nil
	if msg.keptBytes then Comm.kept = Comm.kept - msg.keptBytes end
	local M = Comm.module
	M:Cancel(msg)
	M:Cancel(msg.want)
	Jobs.Cancel(msg.owner, msg)
	Bump(ok and "sentOk" or "sentFail")
	report(msg, ok, reason)
	return free(msg)
end
Comm.Finish, Comm.Report = finish, report

local feed

local function onSent(msg, didSend)
	msg.inCTL = msg.inCTL - 1
	if msg.dead then return end
	if not didSend then return finish(msg, false, "notsent") end
	msg.sent = msg.sent + 1
	Bump("outChunks")
	local seq = msg.q and msg.q[msg.sent] or msg.sent
	Bump("outBytes", #msg.chunks[seq])
	if msg.ptarget then sentAt[msg.ptarget] = GetTime() end
	if not msg.q and msg.onProgress and msg.owner.active then
		Scheduler.call(msg.owner, msg.onProgress, msg.sent, msg.total)
		if msg.dead then return end
	end
	if msg.sent == msg.qn then return Comm.PassDone(msg) end
	return feed(msg)
end

function feed(msg)
	if msg.feeding then return end
	msg.feeding = true
	local window, transport = cfg.window, Comm.transport
	while not msg.dead and msg.busy and msg.inCTL < window and msg.qi <= msg.qn do
		local seq = msg.q and msg.q[msg.qi] or msg.qi
		msg.qi = msg.qi + 1
		msg.inCTL = msg.inCTL + 1
		local text = msg.chunks[seq]
		transport(msg.prio, text, msg.pdist, msg.ptarget, msg.port, onSent, msg)
	end
	msg.feeding = nil
end

function Comm.StartPass(msg, q, dist, target)
	if msg.total > 1 and not msg.slot then
		if Comm.passes >= cfg.maxOpen - 1 then
			waiting[#waiting + 1] = { msg, q, dist, target }
			msg.waiting, msg.qi = true, 1
			return
		end
		msg.slot, Comm.passes = true, Comm.passes + 1
	end
	msg.q, msg.qn, msg.qi, msg.sent = q, q and #q or msg.total, 1, 0
	msg.pdist, msg.ptarget = dist, target
	msg.busy = true
	return feed(msg)
end

local function ready(msg, wire, flags, adler, rawLen)
	if msg.dead then return end
	local limit = Comm.limits[msg.port] or cfg.limit
	local body = cfg.chunk - Comm.overhead
	local first = body - 12 - #msg.port
	local total = 1 + ceil(max(#wire - first, 0) / body)
	if #wire > limit or rawLen > limit * 16 or rawLen > 16777215 or total > 4095 then return finish(msg, false, "toobig") end

	if msg.reliable then flags = flags + RELIABLE end
	local id, Head = msg.id, Comm.Head
	local chunks = { Comm.First(id, total, flags, adler, rawLen, msg.port) .. sub(wire, 1, first) }
	local pos = first + 1
	for seq = 2, total do
		chunks[seq] = Head("D", id, seq, total) .. sub(wire, pos, pos + body - 1)
		pos = pos + body
	end
	msg.chunks, msg.total, msg.bytes = chunks, total, #wire
	return Comm.StartPass(msg, nil, msg.dist, msg.target)
end

local function failed(msg)
	return finish(msg, false, "encode")
end

local function newId()
	local id = Comm.nextId
	for _ = 1, 4096 do
		id = (id + 1) % 4096
		if not out[id] then
			Comm.nextId = id
			return id
		end
	end
end

function Comm.Send(owner, port, value, dist, opts)
	if not Comm.ValidPort(port) then error(L["a port is up to 16 characters: letters, digits, _ and ."], 3) end
	local prio = opts and opts.prio or "NORMAL"
	if not PRIO[prio] then error(L["prio is ALERT, NORMAL or BULK"], 3) end
	local target
	if dist == "WHISPER" then
		target = opts and opts.to
		if type(target) ~= "string" or target == "" then error(L["a whisper needs opts.to"], 3) end
	elseif dist == "GROUP" then
		dist = Comm.GroupChannel()
	elseif not CHANNEL[dist] then
		error(L["the channel is RAID, PARTY, GROUP, GUILD, INSTANCE_CHAT or WHISPER"], 3)
	end

	local msg = {
		id = newId(), owner = owner, port = port, dist = dist, target = target, prio = prio,
		reliable = opts and opts.reliable or false,
		onProgress = opts and opts.onProgress, onDone = opts and opts.onDone,
		inCTL = 0, sent = 0, tries = 0, want = {},
	}
	if not dist then
		report(msg, false, "nogroup")
		return nil
	end
	if not msg.id then
		report(msg, false, "busy")
		return nil
	end
	out[msg.id] = msg
	local ok, err = pcall(Comm.Encode, msg, value, ready, failed)
	if not ok then
		msg.reported = true
		finish(msg, false)
		error(err, 3)
	end
	return msg
end

function Comm.Cancel(msg)
	if type(msg) ~= "table" or msg.dead or out[msg.id] ~= msg then return end
	local started = msg.chunks and msg.qi > 1
	msg.reported = true
	finish(msg, false)
	if started and (msg.total > 1 or msg.reliable) then Comm.Control("X", msg.dist, msg.target, msg.id, 0) end
end

function Comm.CancelOwner(owner)
	for _, msg in pairs(out) do
		if msg.owner == owner then Comm.Cancel(msg) end
	end
end

function Comm.CountOwner(owner)
	local n = 0
	for _, msg in pairs(out) do
		if msg.owner == owner then n = n + 1 end
	end
	return n
end

local function noted(target, sent)
	if sent and target then sentAt[target] = GetTime() end
end

function Comm.Control(t, dist, target, id, code, body)
	Bump("ctl" .. t)
	Comm.transport("NORMAL", Comm.Head(t, id, code, 0) .. (body or ""), dist, target, "InnKFW.ctl", noted, target)
end
