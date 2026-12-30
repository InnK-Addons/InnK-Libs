local _, ns = ...
if ns.legacy then return end

local GetTime, tostring, wipe, pcall, type = GetTime, tostring, wipe, pcall, type
local Log = ns.Log

local WINDOW, STORM, MAX_TEXTS = 10, 20, 50

local Errors = {}
ns.Errors = Errors

local faults = {}
Errors.faults = faults

function Errors.report(text)
	geterrorhandler()(text)
end

-- Чужой __tostring не должен прерывать сверку модулей или общую очередь.
function Errors.Text(err)
	if type(err) == "string" then return err end
	local ok, message = pcall(tostring, err)
	return ok and type(message) == "string" and message or type(err)
end

function ns.Fault(o, err)
	local now = GetTime()
	err = Errors.Text(err)
	local f = faults[o]
	if not f then
		f = { seen = {}, texts = 0, start = now, burst = 0, total = 0 }
		faults[o] = f
	end
	f.total = f.total + 1
	if now - f.start > WINDOW then f.start, f.burst = now, 0 end
	f.burst = f.burst + 1

	local s = f.seen[err]
	if s and now - s.t < WINDOW then
		s.n = s.n + 1
	else
		local repeats = s and s.n or 0
		if not s then
			if f.texts >= MAX_TEXTS then
				wipe(f.seen)
				f.texts = 0
			end
			s = {}
			f.seen[err] = s
			f.texts = f.texts + 1
		end
		s.t, s.n = now, 0
		local text = "[InnKFW:" .. (o.id or "?") .. "] " .. err
		if repeats > 0 then text = text .. " (x" .. repeats + 1 .. ")" end
		Log.Add(o, "error", text)
		pcall(Errors.report, text)
	end

	if f.burst > STORM then
		f.burst = 0
		local onStorm = Errors.onStorm
		if onStorm then onStorm(o, err) end
	end
end

function Errors.Total(o)
	local f = faults[o]
	return f and f.total or 0
end
