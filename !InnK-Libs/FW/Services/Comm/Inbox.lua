local ns = select(2, ...) or InnKFW._ns
if ns.legacy then return end

local byte, sub, concat, ceil, random, format = string.byte, string.sub, table.concat, math.ceil, math.random, string.format
local GetTime, wipe = GetTime, wipe
local L = ns.L

local Comm = ns.Comm
local cfg, peers, floodN, blocked = Comm.cfg, Comm.peers, Comm.floodN, Comm.blocked
local lists = Comm.sig.lists
local Bump = Comm.Bump
local D, V = Comm.D, Comm.V
local TD, TA, TN, TX = Comm.T.D, Comm.T.A, Comm.T.N, Comm.T.X

local NOPORT = 2

local function maxChunks(limit)
	-- У отправителя может быть другой размер пакета.
	return ceil(limit / (Comm.minChunk - Comm.overhead)) + 1
end

local function ignore(peer, id, adler, now)
	peer.ign[id], peer.ignT[id] = adler or true, now + cfg.ttl
end
Comm.Ignore = ignore

local function close(asm)
	asm.closed = true
	local peer = asm.peer
	if peer.asm[asm.id] == asm then peer.asm[asm.id] = nil end
	if not asm.full then peer.open = peer.open - 1 end
	Comm.bufBytes = Comm.bufBytes - asm.bytes
	Comm.module:Cancel(asm)
end

function Comm.Drop(asm)
	if asm.closed then return end
	if asm.decoding then ns.Jobs.Cancel(Comm.module, asm) end
	close(asm)
	asm.parts = nil
end

local function open(peer, sender, id, total, dist)
	if total > 1 and peer.open >= cfg.maxOpen then
		Bump("dropLimit")
		return nil
	end
	local asm = {
		peer = peer, sender = sender, id = id, total = total, dist = dist,
		parts = {}, have = 0, bytes = 0, rounds = 0,
		ttl = cfg.ttl + (dist ~= "WHISPER" and 0.2 + random() * 0.8 or 0),
	}
	asm.onTTL = function() return Comm.Expire(asm) end
	peer.asm[id] = asm
	peer.open = peer.open + 1
	return asm
end

local function store(asm, seq, data, now)
	local parts = asm.parts
	if not parts[seq] then
		parts[seq] = data
		asm.have = asm.have + 1
		asm.bytes = asm.bytes + #data
		Comm.bufBytes = Comm.bufBytes + #data
		if Comm.bufBytes > cfg.maxBuf or asm.bytes > (asm.limit or cfg.limit) then
			Bump("dropLimit")
			ignore(asm.peer, asm.id, asm.adler, now)
			return Comm.Drop(asm)
		end
	end
	if asm.have == asm.total and asm.port then
		-- Резервируем id и объём до конца разбора, включая очередь задач.
		Comm.module:Cancel(asm)
		asm.parts = nil
		asm.full, asm.peer.open = true, asm.peer.open - 1
		return Comm.Decode(asm, concat(parts, "", 1, asm.total))
	end
	Comm.module:Timer(asm, asm.ttl, asm.onTTL)
end

local function data(text, dist, sender, id, seq, total, now)
	if seq < 1 or seq > total then return Bump("dropBad") end
	local peer = peers[sender]
	if not peer then
		peer = { asm = {}, open = 0, ign = {}, ignT = {}, done = {}, ring = {}, ri = 0 }
		peers[sender] = peer
	end
	peer.last = now
	local asm, ig = peer.asm[id], peer.ign[id]
	if asm and asm.decoding then return Bump("dropIgnored") end

	if seq > 1 then
		if ig then
			if now < peer.ignT[id] then
				peer.ignT[id] = now + cfg.ttl
				return Bump("dropIgnored")
			end
			peer.ign[id], peer.ignT[id] = nil, nil
		end
		if asm and asm.total ~= total then
			Comm.Drop(asm)
			asm = nil
		end
		if not asm then
			if total > maxChunks(cfg.limit) then return Bump("dropLimit") end
			asm = open(peer, sender, id, total, dist)
			if not asm then return ignore(peer, id, nil, now) end
		end
		return store(asm, seq, sub(text, 9), now)
	end

	local flags, adler, rawLen, port, pos = Comm.ParseFirst(text)
	if not flags then return Bump("dropBad") end
	local reliable = flags % 4 >= 2
	if reliable and peer.done[id * 4294967296 + adler] then
		if asm then Comm.Drop(asm) end
		ignore(peer, id, adler, now)
		Bump("dup")
		if dist == "WHISPER" then Comm.Control("A", "WHISPER", sender, id, 0) end
		return
	end
	if ig then
		if ig == adler and now < peer.ignT[id] then
			peer.ignT[id] = now + cfg.ttl
			return Bump("dropIgnored")
		end
		peer.ign[id], peer.ignT[id] = nil, nil
	end

	local limit = Comm.limits[port] or cfg.limit
	local listened = lists[port]
	if not listened or total > maxChunks(limit) or rawLen > limit * 16 then
		ignore(peer, id, adler, now)
		if asm then Comm.Drop(asm) end
		if listened then return Bump("dropLimit") end
		Bump("dropNoPort")
		if reliable and dist == "WHISPER" then Comm.Control("N", "WHISPER", sender, id, NOPORT) end
		return
	end

	if asm and (asm.total ~= total or asm.adler and asm.adler ~= adler) then
		Comm.Drop(asm)
		asm = nil
	end
	if not asm then
		asm = open(peer, sender, id, total, dist)
		if not asm then return ignore(peer, id, adler, now) end
	end
	if not asm.port then
		asm.port, asm.flags, asm.adler, asm.rawLen, asm.limit = port, flags, adler, rawLen, limit
	end
	return store(asm, 1, sub(text, pos), now)
end

function Comm.OnChunk(text, dist, sender)
	if #text < 8 or #text + #Comm.prefix > Comm.maxChunk then return Bump("dropBad") end
	local t, v, a, b, c, d, e, f = byte(text, 1, 8)
	a, b, c, d, e, f = D[a], D[b], D[c], D[d], D[e], D[f]
	if v ~= V or not (a and b and c and d and e and f) then return Bump("dropBad") end

	local now = GetTime()
	if now - Comm.floodT >= 1 then
		wipe(floodN)
		Comm.floodT = now
	end
	local n = (floodN[sender] or 0) + 1
	floodN[sender] = n
	local till = blocked[sender]
	if till then
		if now < till then return Bump("dropFlood") end
		blocked[sender] = nil
	end
	if n > cfg.flood then
		blocked[sender] = now + cfg.floodBlock
		return Bump("dropFlood")
	end

	Bump("inChunks")
	Bump("inBytes", #text)
	local id, seq, total = a * 64 + b, c * 64 + d, e * 64 + f
	if t == TD then return data(text, dist, sender, id, seq, total, now) end
	if total ~= 0 then return Bump("dropBad") end
	if t == TA and seq == 0 and #text == 8 and dist == "WHISPER" then return Comm.OnAck(sender, id) end
	if t == TN and dist == "WHISPER" and seq <= 2 then
		if seq == 1 then
			if #text == 8 or #text % 4 ~= 0 then return Bump("dropBad") end
		elseif #text ~= 8 then
			return Bump("dropBad")
		end
		return Comm.OnNack(sender, id, seq, text)
	end
	if t == TX and seq == 0 and #text == 8 then return Comm.OnCancel(sender, id) end
	return Bump("dropBad")
end

function Comm.Deliver(asm, value)
	Comm.Verified(asm)
	Bump("delivered")
	return Comm.fire(lists, asm.port, value, asm.sender, asm.dist)
end

function Comm.Broken(asm)
	Bump("broken")
	ns.Log.Add(Comm.module, "warn", format(L["a message from %s on port %s failed to unpack"], asm.sender, asm.port))
end
