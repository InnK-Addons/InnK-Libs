local ns = select(2, ...) or InnKFW._ns
if ns.legacy then return end

local pairs, format, GetTime, max = pairs, string.format, GetTime, math.max
local Print = ns.Print
local L = ns.L

local Comm = ns.Comm

local function line(text)
	DEFAULT_CHAT_FRAME:AddMessage("  " .. text)
end

function Comm.Queues()
	local ports, open = {}, 0
	for _, msg in pairs(Comm.out) do
		local q = ports[msg.port]
		if not q then
			q = { messages = 0, chunks = 0 }
			ports[msg.port] = q
		end
		q.messages = q.messages + 1
		if msg.busy then q.chunks = q.chunks + msg.qn - msg.sent end
	end
	for _, peer in pairs(Comm.peers) do open = open + peer.open end
	return ports, open
end

function Comm.Diag()
	if not Comm.module.active then
		Print(L["the network is off: no enabled module needs it"])
		return
	end
	local stat, now = Comm.stat, GetTime()
	local function s(key) return stat[key] or 0 end
	local mark = Comm.mark or { at = Comm.since, out = 0, inb = 0 }
	local dt = max(now - mark.at, 0.001)
	Print(format(L["network: sent %d chunks (%d B), received %d chunks (%d B)"],
		s("outChunks"), s("outBytes"), s("inChunks"), s("inBytes")))
	line(format(L["over the last %.0f s: out %.0f B/s, in %.0f B/s"],
		dt, (s("outBytes") - mark.out) / dt, (s("inBytes") - mark.inb) / dt))
	line(format(L["messages: sent %d, failed %d, delivered %d, duplicates %d"],
		s("sentOk"), s("sentFail"), s("delivered"), s("dup")))
	line(format(L["errors: Adler32 %d, unpack %d; re-requests: sent %d, received %d, chunks resent %d"],
		s("adler"), s("broken"), s("nackOut"), s("nackIn"), s("resent")))
	line(format(L["dropped: flood %d, limits %d, no port %d, ignored %d, malformed %d, expired %d"],
		s("dropFlood"), s("dropLimit"), s("dropNoPort"), s("dropIgnored"), s("dropBad"), s("expired")))
	local ports, open = Comm.Queues()
	for port, q in pairs(ports) do
		line(format(L["queue %s: messages %d, chunks left %d"], port, q.messages, q.chunks))
	end
	line(format(L["assembling: %d messages, %d B; kept for re-requests: %d B"], open, Comm.bufBytes, Comm.kept))
	if ns.Peers.module.active then line(format(L["players with the core seen: %d"], ns.Peers.count)) end
	Comm.mark = { at = now, out = s("outBytes"), inb = s("inBytes") }
end
