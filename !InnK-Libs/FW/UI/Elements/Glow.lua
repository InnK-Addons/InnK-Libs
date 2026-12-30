local ns = select(2, ...) or InnKFW._ns
if ns.legacy then return end

local type, sub = type, string.sub

local UI = ns.UI
local Element, Style = UI.Element, UI.Style

local KEY = "InnKFW"
local EMPTY = {}

local function colorOf(el, v)
	if type(v) == "string" and sub(v, 1, 1) == "$" then v = el.sheet:Get(sub(v, 2)) end
	return Style.Color(v) or UI.WHITE
end

function Element:StopGlow()
	local kind = self.glow
	if not kind then return end
	self.glow = nil
	local halo = self.halo
	self.halo = nil
	if halo and halo.kind then halo:Release() end
	local LCG = LibStub("InnK-FW-Glow", true)
	if not LCG or kind == "pulse" then return end
	local f = self.frame
	if kind == "pixel" then
		LCG.PixelGlow_Stop(f, KEY)
	elseif kind == "autocast" then
		LCG.AutoCastGlow_Stop(f, KEY)
	else
		LCG.ButtonGlow_Stop(f)
	end
end

function Element:Glow(kind, opts)
	if self.kind.region or not self.children then return end
	self:StopGlow()
	kind, opts = kind or "pixel", opts or EMPTY
	local c = colorOf(self, opts.color or "$accent")
	if kind == "pulse" then
		local spread = opts.spread or 3
		local halo = UI.New(self.ui, "block", self, {
			style = { cover = spread, borderColor = c, borderWidth = opts.width or 2, radius = (self.cs.radius or 0) + spread },
		})
		halo:Animate({ alpha = opts.low or 0.15, loop = "pingpong" }, opts.period or 0.6, "inout")
		self.halo, self.glow = halo, kind
		return
	end
	local LCG = LibStub("InnK-FW-Glow", true)
	if not LCG then return end
	local f = self.frame
	if kind == "pixel" then
		LCG.PixelGlow_Start(f, c, opts.lines, opts.frequency, opts.length, opts.thickness, opts.x, opts.y, opts.border, KEY)
	elseif kind == "autocast" then
		LCG.AutoCastGlow_Start(f, c, opts.lines, opts.frequency, opts.scale, opts.x, opts.y, KEY)
	else
		kind = "button"
		LCG.ButtonGlow_Start(f, c, opts.frequency)
	end
	self.glow = kind
end
