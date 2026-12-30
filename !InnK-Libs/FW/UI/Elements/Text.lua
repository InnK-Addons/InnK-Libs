local ns = select(2, ...) or InnKFW._ns
if ns.legacy then return end

local tostring, max, floor, ceil = tostring, math.max, math.floor, math.ceil
local STANDARD_TEXT_FONT = STANDARD_TEXT_FONT

local UI = ns.UI
local Layout = UI.Layout
local inherited = UI.Inherited

local ALIGN = { left = "LEFT", center = "CENTER", right = "RIGHT" }

UI.Type("text", {
	frame = "FontString",
	region = true,
	weak = true,
	paint = function(el, cs)
		local fs = el.frame
		local face = UI.Media("font", inherited(el, cs, "fontFace") or STANDARD_TEXT_FONT)
		local size = inherited(el, cs, "fontSize") or 12
		local flags = inherited(el, cs, "fontFlags") or ""
		if el.face ~= face or el.fsize ~= size or el.flags ~= flags then
			if not fs:SetFont(face, size, flags) then
				face = STANDARD_TEXT_FONT
				fs:SetFont(face, size, flags)
			end
			el.face, el.fsize, el.flags, el.checkFont = face, size, flags, true
			el.nw = nil
			Layout.Dirty(el)
		end
		local c = inherited(el, cs, "color") or UI.WHITE
		fs:SetTextColor(c[1], c[2], c[3], c[4] or 1)
		local sh = inherited(el, cs, "shadowText")
		if sh then
			fs:SetShadowColor(sh[1], sh[2], sh[3], sh[4] or 1)
			fs:SetShadowOffset(1, -1)
		else
			fs:SetShadowOffset(0, 0)
		end
		fs:SetJustifyH(ALIGN[cs.textAlign] or "LEFT")
		local wrap = cs.textWrap and true or false
		if el.wrap ~= wrap then
			el.wrap = wrap
			fs:SetWordWrap(wrap)
			el.nw = nil
		end
	end,
	measure = function(el, aw)
		local fs = el.frame
		if not el.nw then
			fs:SetWidth(0)
			fs:SetHeight(0)
			if el.checkFont then
				el.checkFont = nil
				local _, actual = fs:GetFont()
				if not actual or math.abs(actual - el.fsize) > 0.01 then
					fs:SetFont(el.face, el.fsize, el.flags)
				end
			end
			local px = UI.Pixel(fs:GetParent())
			el.nw, el.nh = ceil(fs:GetStringWidth() / px - 0.001) * px, max(fs:GetStringHeight(), el.fsize or 0)
			el.w, el.h = nil, nil
		end
		if el.wrap and aw and el.nw > aw then
			fs:SetHeight(0)
			fs:SetWidth(aw)
			el.w, el.h = nil, nil
			return aw, fs:GetStringHeight()
		end
		return el.nw, el.nh
	end,
	sized = function(el, w)
		el.truncated = not el.wrap and el.nw and el.nw > w + 0.5 or false
	end,
	setColor = function(el, r, g, b, a)
		el.frame:SetTextColor(r, g, b, a)
	end,
	reset = function(el)
		el.frame:SetText("")
	end,
	set = {
		text = function(el, v)
			v = v == nil and "" or tostring(v)
			if el.text == v then return end
			el.text = v
			el.frame:SetText(v)
			el.nw = nil
			Layout.Dirty(el)
		end,
	},
})

local function tint(el, cs)
	local c = cs.color
	if c == nil and el.kind.tinted then c = inherited(el, cs, "color") end
	c = c or UI.WHITE
	el.frame:SetVertexColor(c[1], c[2], c[3], (c[4] or 1) * (cs.alpha or 1))
end

UI.Type("icon", {
	frame = "Texture",
	region = true,
	rigid = true,
	tinted = true,
	paint = tint,
	measure = function(el)
		local s = el.size or 16
		return s, s
	end,
	setColor = function(el, r, g, b, a)
		el.frame:SetVertexColor(r, g, b, a)
	end,
	set = {
		icon = function(el, name)
			local file, l, r, t, b = UI.Icon(el.sheet, name)
			el.frame:SetTexture(file)
			el.frame:SetTexCoord(l, r, t, b)
		end,
		texture = function(el, path)
			el.frame:SetTexture(path)
			el.frame:SetTexCoord(0, 1, 0, 1)
		end,
		coords = function(el, c)
			el.frame:SetTexCoord(c[1], c[2], c[3], c[4])
		end,
		size = function(el, n)
			el.size = n
			Layout.Dirty(el)
		end,
	},
})

UI.Type("image", { base = "icon", tinted = false })

UI.Type("line", {
	frame = "Texture",
	region = true,
	alignSelf = "stretch",
	paint = function(el, cs)
		local c = cs.bg or UI.WHITE
		el.frame:SetTexture(ns.Media.white)
		el.frame:SetTexCoord(0, 1, 0, 1)
		el.frame:SetVertexColor(c[1], c[2], c[3], (c[4] or 1) * (cs.alpha or 1))
	end,
	measure = function(el)
		local px = UI.Pixel(el.frame:GetParent())
		local t = max(1, floor((el.cs.thickness or 1) / px + 0.5)) * px
		if el.opts.vertical then return t, 0 end
		return 0, t
	end,
})

UI.atlases = UI.atlases or {}

function UI.Atlas(id, file, icons)
	UI.atlases[id] = { file = file, icons = icons }
end

function UI.Icon(sheet, name)
	local list = UI.Style.Chain(sheet)
	for i = #list, 1, -1 do
		local atlas = UI.atlases[list[i].id]
		local q = atlas and atlas.icons[name]
		if q then return atlas.file, q[1], q[2], q[3], q[4] end
	end
	UI.Warn(string.format(ns.L["no icon %s"], tostring(name)))
	return ns.Media.white, 0, 1, 0, 1
end
