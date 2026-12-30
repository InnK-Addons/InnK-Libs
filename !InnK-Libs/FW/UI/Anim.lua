local ns = select(2, ...) or InnKFW._ns
if ns.legacy then return end

local type, pairs = type, pairs
local pcall = pcall
local Scheduler = ns.Scheduler

local UI = ns.UI
local Layout, Box = UI.Layout, UI.Box

local Anim = UI.Anim or { list = {}, n = 0, setters = {} }
UI.Anim = Anim
local setters = Anim.setters

local EASE = {
	linear = function(t) return t end,
	["in"] = function(t) return t * t end,
	out = function(t) return 1 - (1 - t) * (1 - t) end,
	inout = function(t)
		if t < 0.5 then return 2 * t * t end
		return 1 - 2 * (1 - t) * (1 - t)
	end,
}

function setters.alpha(el, a)
	el.frame:SetAlpha(a)
end

function setters.bg(el, r, g, b, a)
	local box = el.frame.box
	if box then Box.SetBg(box, r, g, b, a) end
end

function setters.borderColor(el, r, g, b, a)
	local box = el.frame.box
	if box then Box.SetBorderColor(box, r, g, b, a) end
end

function setters.color(el, r, g, b, a)
	local set = el.kind.setColor
	if set then set(el, r, g, b, a) end
end

function setters.offset(el, x, y)
	el.ox, el.oy = x, y
	Layout.Move(el)
end

function setters.width(el, w)
	el.fw = w
	Layout.Dirty(el)
end

function setters.height(el, h)
	el.fh = h
	Layout.Dirty(el)
end

function Anim.Start(el, prop, from, to, dur, ease, done, loop)
	local tweens = el.tweens
	if not tweens then
		tweens = {}
		el.tweens = tweens
	end
	local rec = tweens[prop]
	if not rec then
		rec = { from = {}, to = {}, cur = {} }
		tweens[prop] = rec
	end
	rec.on, rec.paused = true, nil
	if not rec.queued then
		rec.queued = true
		local n = Anim.n + 1
		Anim.n = n
		Anim.list[n] = rec
		UI.Wake()
	end
	rec.el, rec.prop, rec.t, rec.dur, rec.ease, rec.done, rec.loop = el, prop, 0, dur, EASE[ease] or EASE.out, done, loop
	local f, t, cur = rec.from, rec.to, rec.cur
	if type(to) == "table" then
		local k = #to == 2 and 2 or 4
		rec.k = k
		for i = 1, k do
			f[i], t[i] = from[i] or (i == 4 and 1 or 0), to[i] or (i == 4 and 1 or 0)
			cur[i] = f[i]
		end
	else
		rec.k = 1
		f[1], t[1], cur[1] = from, to, from
	end
	setters[prop](el, cur[1], cur[2], cur[3], cur[4])
end

function Anim.Pause(el, prop, paused)
	local rec = el.tweens and el.tweens[prop]
	if rec then rec.paused = paused or nil end
end

function Anim.Current(el, prop)
	local rec = el.tweens and el.tweens[prop]
	return rec and rec.on and rec.cur or nil
end

function Anim.Stop(el, prop)
	local tweens = el.tweens
	if not tweens then return end
	if prop then
		if tweens[prop] then tweens[prop].on = false end
		return
	end
	for _, rec in pairs(tweens) do rec.on = false end
end

local function advance(rec, el, dt)
	local t = rec.t + dt
	rec.t = t
	local p = t >= rec.dur and 1 or rec.ease(t / rec.dur)
	local f, to, cur = rec.from, rec.to, rec.cur
	for j = 1, rec.k do cur[j] = f[j] + (to[j] - f[j]) * p end
	setters[rec.prop](el, cur[1], cur[2], cur[3], cur[4])
	return t >= rec.dur
end

function Anim.Step(dt, owner)
	local list = Anim.list
	local i = 1
	while i <= Anim.n do
		local rec = list[i]
		local el = rec.el
		local finished = not rec.on or not el.kind
		if not finished and not rec.paused and (not owner or el.owner == owner) then
			local ok, ended = pcall(advance, rec, el, dt)
			if not ok then
				ns.Fault(el.owner, ended)
				rec.on, finished = false, true
			elseif ended then
				if rec.loop then
					rec.t = 0
					if rec.loop == "pingpong" then rec.from, rec.to = rec.to, rec.from end
				else
					rec.on = false
					local done = rec.done
					rec.done = nil
					if done and el.owner.active then Scheduler.call(el.owner, done, el) end
					-- Завершение может запустить следующее движение того же свойства.
					finished = not rec.on
				end
			end
		end
		if finished then
			rec.on, rec.queued, rec.done = false, false, nil
			local n = Anim.n
			list[i], list[n] = list[n], nil
			Anim.n = n - 1
		else
			i = i + 1
		end
	end
end

function UI.Tick(elapsed)
	Anim.Step(elapsed)
	UI.FlushSheets()
	Layout.Flush()
end

function UI.Wake()
	UI.ticker:Show()
end

UI.ticker = UI.ticker or CreateFrame("Frame")
UI.ticker:SetScript("OnUpdate", function(self, elapsed)
	Scheduler.call(UI.module, UI.Tick, elapsed)
	local pending = UI.pendingSheets
	if Anim.n == 0 and Layout.n == 0 and not (pending and next(pending)) then self:Hide() end
end)
if Anim.n == 0 and Layout.n == 0 then UI.ticker:Hide() end
