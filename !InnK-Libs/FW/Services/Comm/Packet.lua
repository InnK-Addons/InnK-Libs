local ns = select(2, ...) or InnKFW._ns
if ns.legacy then return end

local byte, char, sub, find, floor = string.byte, string.char, string.sub, string.find, math.floor
local type = type

local Comm = ns.Comm

local ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local VERSION = "1"

local C, D = {}, {}
for i = 1, 64 do
	local b = byte(ALPHABET, i)
	C[i - 1] = char(b)
	D[b] = i - 1
end
Comm.D = D
Comm.V = byte(VERSION)
Comm.T = { D = byte("D"), A = byte("A"), N = byte("N"), X = byte("X") }

local function two(n)
	return C[floor(n / 64)] .. C[n % 64]
end

function Comm.Head(t, id, seq, total)
	return t .. VERSION .. two(id) .. two(seq) .. two(total)
end

function Comm.First(id, total, flags, adler, rawLen, port)
	return "D" .. VERSION .. two(id) .. two(1) .. two(total) .. C[flags]
		.. two(floor(adler / 16777216)) .. two(floor(adler / 4096) % 4096) .. two(adler % 4096)
		.. two(floor(rawLen / 4096)) .. two(rawLen % 4096)
		.. port .. ":"
end

function Comm.ParseFirst(text)
	local f, a1, a2, a3, a4, a5, a6, r1, r2, r3, r4 = byte(text, 9, 19)
	f, a1, a2, a3, a4, a5, a6 = D[f], D[a1], D[a2], D[a3], D[a4], D[a5], D[a6]
	r1, r2, r3, r4 = D[r1], D[r2], D[r3], D[r4]
	if not (f and a1 and a2 and a3 and a4 and a5 and a6 and r1 and r2 and r3 and r4) then return nil end
	if f > 6 or f == 5 or a1 > 3 then return nil end
	local stop = find(text, ":", 20, true)
	if not stop or stop > 36 or stop == 20 then return nil end
	local port = sub(text, 20, stop - 1)
	if find(port, "[^%w_.]") then return nil end
	local adler = ((((a1 * 64 + a2) * 64 + a3) * 64 + a4) * 64 + a5) * 64 + a6
	return f, adler, ((r1 * 64 + r2) * 64 + r3) * 64 + r4, port, stop + 1
end

function Comm.ValidPort(port)
	return type(port) == "string" and #port >= 1 and #port <= 16 and not find(port, "[^%w_.]")
end

function Comm.Holes(parts, total, room)
	local out, from = "", nil
	for seq = 1, total + 1 do
		if seq <= total and not parts[seq] then
			from = from or seq
		elseif from then
			if #out + 4 > room then return nil end
			out = out .. two(from) .. two(seq - 1)
			from = nil
		end
	end
	return out
end

function Comm.EachHole(text, pos, total, fn, arg)
	local n = 0
	for i = pos, #text - 3, 4 do
		local a, b, c, d = byte(text, i, i + 3)
		a, b, c, d = D[a], D[b], D[c], D[d]
		if not (a and b and c and d) then return n end
		local from, to = a * 64 + b, c * 64 + d
		if from < 1 or to > total or from > to then return n end
		for seq = from, to do
			fn(arg, seq)
			n = n + 1
		end
	end
	return n
end
