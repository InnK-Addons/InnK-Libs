local ns = select(2, ...) or InnKFW._ns
if ns.legacy then return end

local byte, char, sub, concat, floor = string.byte, string.char, string.sub, table.concat, math.floor
local InCombatLockdown = InCombatLockdown
local Jobs = ns.Jobs

local Comm = ns.Comm
local cfg = Comm.cfg

local THRESHOLD = 96
local INLINE = 8
local COMBAT_BLOCK = 512
local FAST = { level = 1 }
local COMBAT = { level = 1, strategy = "fixed" }

local function slice(t)
	local n = (t.n or 0) + 1
	if n >= 64 then
		t.n = 0
		return true
	end
	t.n = n
end
local ASYNC = { async = true, yieldCheck = slice }

function Comm.Pack(s)
	local LD = Comm.LD
	local data, flags = s, 0
	if #s > THRESHOLD then
		local z = LD:CompressDeflate(s, FAST)
		if #z < #s then data, flags = z, 1 end
	end
	return LD:EncodeForWoWAddonChannel(data), flags, LD:Adler32(data), #s
end

local function packBlocks(job, s)
	local LD = Comm.LD
	local out, n, pos = {}, 0, 1
	while pos <= #s do
		-- У каждого блока своя длина, поэтому размер можно менять между шагами.
		local combat = InCombatLockdown()
		local block = combat and COMBAT_BLOCK or cfg.block
		local z = LD:CompressDeflate(sub(s, pos, pos + block - 1), combat and COMBAT or FAST)
		pos = pos + block
		n = n + 1
		out[n] = char(floor(#z / 256), #z % 256) .. z
		job:Step(64)
	end
	local data, flags = concat(out), 4
	if #data >= #s then data, flags = s, 0 end
	job:Step(64)
	local adler = LD:Adler32(data)
	job:Step(64)
	return LD:EncodeForWoWAddonChannel(data), flags, adler
end

function Comm.Encode(msg, value, ready, fail)
	local step = Comm.LS:SerializeAsyncEx(ASYNC, value)
	local combat = InCombatLockdown()
	local done, s
	for _ = 1, combat and 1 or INLINE do
		done, s = step()
		if done then break end
	end
	if done and #s <= (combat and THRESHOLD or cfg.block) then return ready(msg, Comm.Pack(s)) end

	local wire, flags, adler
	Jobs.Run(msg.owner, msg, function(job)
		while not done do
			done, s = step()
			job:Step(64)
		end
		wire, flags, adler = packBlocks(job, s)
	end, {
		done = function() return ready(msg, wire, flags, adler, #s) end,
		fail = function(err) return fail(msg, err) end,
	})
end

local function inflate(job, data, flags, rawLen)
	local LD, block = Comm.LD, cfg.block
	if flags % 8 >= 4 then
		local out, n, pos, size, len = {}, 0, 1, 0, #data
		while pos <= len do
			local hi, lo = byte(data, pos, pos + 1)
			if not lo then return nil end
			local stop = pos + 1 + hi * 256 + lo
			if stop - pos > block + 66 or stop > len then return nil end
			local raw = LD:DecompressDeflate(sub(data, pos + 2, stop))
			if not raw or #raw > block then return nil end
			size = size + #raw
			if size > rawLen then return nil end
			n = n + 1
			out[n] = raw
			pos = stop + 1
			if job then job:Step(64) end
		end
		data = concat(out)
	elseif flags % 2 >= 1 then
		if #data > block + 64 then return nil end
		data = LD:DecompressDeflate(data)
	end
	if not data or #data ~= rawLen then return nil end
	return data
end

function Comm.Decode(asm, wire)
	local LD, LS = Comm.LD, Comm.LS
	local inline = InCombatLockdown() and COMBAT_BLOCK or cfg.block
	if #wire <= inline and asm.rawLen <= inline then
		Comm.Drop(asm)
		local data = LD:DecodeForWoWAddonChannel(wire)
		if not data or LD:Adler32(data) ~= asm.adler then return Comm.Corrupt(asm) end
		data = inflate(nil, data, asm.flags, asm.rawLen)
		if not data then return Comm.Broken(asm) end
		local ok, value = LS:Deserialize(data)
		if not ok then return Comm.Broken(asm) end
		return Comm.Deliver(asm, value)
	end

	local state, value = "broken", nil
	asm.decoding = true
	Jobs.Run(Comm.module, asm, function(job)
		local data = LD:DecodeForWoWAddonChannel(wire)
		job:Step(64)
		if not data or LD:Adler32(data) ~= asm.adler then
			state = "corrupt"
			return
		end
		job:Step(64)
		data = inflate(job, data, asm.flags, asm.rawLen)
		if not data then return end
		local step = LS:DeserializeAsync(data, ASYNC)
		local done, ok, v
		repeat
			done, ok, v = step()
			job:Step(64)
		until done
		if ok then state, value = "ok", v end
	end, {
		done = function()
			Comm.Drop(asm)
			if state == "ok" then return Comm.Deliver(asm, value) end
			if state == "corrupt" then return Comm.Corrupt(asm) end
			return Comm.Broken(asm)
		end,
		fail = function()
			Comm.Drop(asm)
			return Comm.Broken(asm)
		end,
	})
end
