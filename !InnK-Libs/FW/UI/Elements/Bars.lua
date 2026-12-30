local ns = select(2, ...) or InnKFW._ns
if ns.legacy then return end

local max, min, floor, format = math.max, math.min, math.floor, string.format

local UI = ns.UI
local Layout, Anim, Box = UI.Layout, UI.Anim, UI.Box

local function fit(el)
	local w = el.w
	if not w or w <= 0 then return end
	local cs = el.cs
	local inner = w - (cs.padL or 0) - (cs.padR or 0)
	local top = el.max or el.opts.max or 1
	local p = top > 0 and max(0, min(1, (el.value or 0) / top)) or 0
	local fw = max(0.01, p * inner)
	local fill = el.fill
	if fill.fw ~= fw then
		fill.fw = fw
		Layout.Dirty(fill)
	end
end

local function label(el, name, v)
	local p = el[name]
	if not (p and p.kind) then
		local over = el.over
		if not (over and over.kind) then
			over = UI.New(el.ui, "stack", el, nil, "bar/over")
			over.frame:SetFrameLevel(el.fill.frame:GetFrameLevel() + 1)
			el.over = over
		end
		p = UI.New(el.ui, "text", over, nil, "bar/" .. name)
		el[name] = p
	end
	p:Set("text", v)
end

local bar = UI.Type("bar", {
	base = "block",
	layout = "stack",
	fit = fit,
	build = function(el)
		el.fill = UI.New(el.ui, "block", el, nil, "bar/fill")
	end,
	sized = function(el, w, h)
		local cs = el.cs
		if (cs.radius or 0) > 0 then Box.Apply(el.frame, cs, w, h) end
		fit(el)
	end,
	set = {
		value = function(el, v)
			el.value = v
			fit(el)
		end,
		max = function(el, v)
			el.max = v
			fit(el)
		end,
		text = function(el, v) label(el, "label", v) end,
		right = function(el, v) label(el, "right", v) end,
	},
})

function Anim.setters.value(el, v)
	el.value = v
	local refit = el.kind.fit
	if refit then refit(el) end
	local total = el.timer
	if total then
		local tenths = floor(v * total * 10)
		if tenths ~= el.tenths then
			el.tenths = tenths
			label(el, "right", format("%.1f", tenths / 10))
		end
	end
end

function bar:Start(duration, done)
	self.max, self.timer, self.tenths = 1, duration, nil
	Anim.Start(self, "value", 1, 0, duration, "linear", done)
end

function bar:Stop()
	self.timer = nil
	Anim.Stop(self, "value")
end

UI.Type("cdframe", {
	frame = "Cooldown",
	template = "CooldownFrameTemplate",
	pool = "Cooldown",
	measure = function() return 0, 0 end,
})

local cooldown = UI.Type("cooldown", {
	base = "block",
	layout = "stack",
	build = function(el, opts)
		el.image = UI.New(el.ui, "image", el, { texture = opts.texture, icon = opts.icon })
		el.cd = UI.New(el.ui, "cdframe", el)
	end,
	set = {
		texture = function(el, v) el.image:Set("texture", v) end,
	},
})

function cooldown:SetCooldown(start, duration)
	self.cd.frame:SetCooldown(start, duration)
end
