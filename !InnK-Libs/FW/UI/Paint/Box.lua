local ns = select(2, ...) or InnKFW._ns
if ns.legacy then return end

local floor, max, min, abs, strfind = math.floor, math.max, math.min, math.abs, string.find
local GetPhysicalScreenSize, GetCVar, tonumber, strmatch = GetPhysicalScreenSize, GetCVar, tonumber, string.match

local UI = ns.UI
local Media = ns.Media
local WHITE = Media.white
local CORNERS = Media.path .. "Textures\\corners.tga"

local RADII = { 2, 3, 4, 5, 6, 7, 8, 10, 12, 14, 16, 20, 24 }
local CELL, SIZE = 26, 256
local SPREAD, CUT = 12, 0.375

local X = {}
do
	local x = 0
	for i = 1, #RADII do
		X[i] = x
		x = x + RADII[i] + 2
	end
end

local Box = UI.Box or {}
UI.Box = Box

function UI.Pixel(frame)
	local h
	if GetPhysicalScreenSize then
		local _
		_, h = GetPhysicalScreenSize()
	else
		h = tonumber(strmatch(GetCVar("gxResolution") or "", "x(%d+)"))
	end
	return 768 / ((h or 768) * frame:GetEffectiveScale())
end

local function tex(box, layer, file)
	local t = box.frame:CreateTexture(nil, layer)
	t:SetTexture(file or WHITE)
	return t
end

local function tile(px)
	local best, diff = 1, 1e9
	for i = 1, #RADII do
		local d = abs(RADII[i] - px)
		if d < diff then best, diff = i, d end
	end
	return best
end

local function coords(t, index, row, flipX, flipY)
	local r = RADII[index]
	local l, rr = X[index] / SIZE, (X[index] + r) / SIZE
	local top, bottom = row * CELL / SIZE, (row * CELL + r) / SIZE
	if flipX then l, rr = rr, l end
	if flipY then top, bottom = bottom, top end
	t:SetTexCoord(l, rr, top, bottom)
end

local POINTS = { "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }

local function corners(box, list, layer, index, row, r)
	for i = 1, 4 do
		local t = list[i]
		if not t then
			t = tex(box, layer, CORNERS)
			t:SetPoint(POINTS[i])
			list[i] = t
		end
		coords(t, index, row, i == 2 or i == 4, i > 2)
		t:SetWidth(r)
		t:SetHeight(r)
		t:Show()
	end
end

local function hide(list, n)
	if not list then return end
	for i = 1, n do
		if list[i] then list[i]:Hide() end
	end
end

local function color(list, n, c)
	local r, g, b, a = c[1], c[2], c[3], c[4] or 1
	for i = 1, n do
		local t = list[i]
		if t then t:SetVertexColor(r, g, b, a) end
	end
end

local function has(sides, s)
	return not sides or strfind(sides, s, 1, true) ~= nil
end

local function geometry(box, r, bw, n, sides)
	local f = box.frame
	local fill = box.fill
	local edges = box.edges
	fill[1]:ClearAllPoints()
	fill[1]:Show()
	if bw > 0 then
		for i = 1, 4 do
			if not edges[i] then edges[i] = tex(box, "BORDER") end
			edges[i]:ClearAllPoints()
		end
	end
	if r > 0 then
		local index = tile(r / box.px)
		if bw > 0 then
			corners(box, box.ring, "BORDER", index, n == 1 and 1 or 3, r)
			corners(box, box.inner, "BACKGROUND", index, n == 1 and 2 or 4, r)
		else
			hide(box.ring, 4)
			corners(box, box.inner, "BACKGROUND", index, 0, r)
		end
		fill[1]:SetPoint("TOPLEFT", r, -bw)
		fill[1]:SetPoint("BOTTOMRIGHT", -r, bw)
		for i = 2, 3 do
			if not fill[i] then fill[i] = tex(box, "BACKGROUND") end
			fill[i]:ClearAllPoints()
			fill[i]:Show()
		end
		fill[2]:SetPoint("TOPLEFT", bw, -r)
		fill[2]:SetPoint("BOTTOMRIGHT", f, "BOTTOMLEFT", r, r)
		fill[3]:SetPoint("TOPRIGHT", -bw, -r)
		fill[3]:SetPoint("BOTTOMLEFT", f, "BOTTOMRIGHT", -r, r)
		if bw > 0 then
			edges[1]:SetPoint("TOPLEFT", r, 0)
			edges[1]:SetPoint("TOPRIGHT", -r, 0)
			edges[1]:SetHeight(bw)
			edges[2]:SetPoint("BOTTOMLEFT", r, 0)
			edges[2]:SetPoint("BOTTOMRIGHT", -r, 0)
			edges[2]:SetHeight(bw)
			edges[3]:SetPoint("TOPLEFT", 0, -r)
			edges[3]:SetPoint("BOTTOMLEFT", 0, r)
			edges[3]:SetWidth(bw)
			edges[4]:SetPoint("TOPRIGHT", 0, -r)
			edges[4]:SetPoint("BOTTOMRIGHT", 0, r)
			edges[4]:SetWidth(bw)
			for i = 1, 4 do edges[i]:Show() end
		else
			hide(edges, 4)
		end
		return
	end
	hide(box.ring, 4)
	hide(box.inner, 4)
	if fill[2] then fill[2]:Hide() end
	if fill[3] then fill[3]:Hide() end
	if bw <= 0 then
		hide(edges, 4)
		fill[1]:SetAllPoints()
		return
	end
	local t, b, l, rt = has(sides, "t") and bw or 0, has(sides, "b") and bw or 0, has(sides, "l") and bw or 0, has(sides, "r") and bw or 0
	fill[1]:SetPoint("TOPLEFT", l, -t)
	fill[1]:SetPoint("BOTTOMRIGHT", -rt, b)
	edges[1]:SetPoint("TOPLEFT")
	edges[1]:SetPoint("TOPRIGHT")
	edges[1]:SetHeight(bw)
	edges[2]:SetPoint("BOTTOMLEFT")
	edges[2]:SetPoint("BOTTOMRIGHT")
	edges[2]:SetHeight(bw)
	edges[3]:SetPoint("TOPLEFT", 0, -t)
	edges[3]:SetPoint("BOTTOMLEFT", 0, b)
	edges[3]:SetWidth(bw)
	edges[4]:SetPoint("TOPRIGHT", 0, -t)
	edges[4]:SetPoint("BOTTOMRIGHT", 0, b)
	edges[4]:SetWidth(bw)
	edges[1][t > 0 and "Show" or "Hide"](edges[1])
	edges[2][b > 0 and "Show" or "Hide"](edges[2])
	edges[3][l > 0 and "Show" or "Hide"](edges[3])
	edges[4][rt > 0 and "Show" or "Hide"](edges[4])
end

local function slice(box, l, r, t, b)
	local s = tex(box, "BACKGROUND", Media.shadow)
	s:SetTexCoord(l, r, t, b)
	return s
end

local function spread(box, n)
	local f, list = box.frame, box.shadow
	local drop = -n / 3
	for i = 1, 4 do
		list[i]:SetWidth(n * 2)
		list[i]:SetHeight(n * 2)
	end
	list[1]:SetPoint("TOPLEFT", f, "TOPLEFT", -n, n + drop)
	list[2]:SetPoint("TOPRIGHT", f, "TOPRIGHT", n, n + drop)
	list[3]:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", -n, -n + drop)
	list[4]:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", n, -n + drop)
end

local function shadow(box)
	local tl, tr = slice(box, 0, CUT, 0, CUT), slice(box, 1 - CUT, 1, 0, CUT)
	local bl, br = slice(box, 0, CUT, 1 - CUT, 1), slice(box, 1 - CUT, 1, 1 - CUT, 1)
	local top, bottom = slice(box, CUT, 1 - CUT, 0, CUT), slice(box, CUT, 1 - CUT, 1 - CUT, 1)
	local left, right = slice(box, 0, CUT, CUT, 1 - CUT), slice(box, 1 - CUT, 1, CUT, 1 - CUT)
	local mid = slice(box, CUT, 1 - CUT, CUT, 1 - CUT)
	local list = { tl, tr, bl, br, top, bottom, left, right, mid }
	top:SetPoint("TOPLEFT", tl, "TOPRIGHT")
	top:SetPoint("BOTTOMRIGHT", tr, "BOTTOMLEFT")
	bottom:SetPoint("TOPLEFT", bl, "TOPRIGHT")
	bottom:SetPoint("BOTTOMRIGHT", br, "BOTTOMLEFT")
	left:SetPoint("TOPLEFT", tl, "BOTTOMLEFT")
	left:SetPoint("BOTTOMRIGHT", bl, "TOPRIGHT")
	right:SetPoint("TOPLEFT", tr, "BOTTOMLEFT")
	right:SetPoint("BOTTOMRIGHT", br, "TOPRIGHT")
	mid:SetPoint("TOPLEFT", tl, "BOTTOMRIGHT")
	mid:SetPoint("BOTTOMRIGHT", br, "TOPLEFT")
	return list
end

local BLACK = { 0, 0, 0, 1 }
local CLEAR = { 0, 0, 0, 0 }

function Box.SetBg(box, r, g, b, a)
	local fill, inner = box.fill, box.inner
	for i = 1, 3 do
		if fill[i] then fill[i]:SetVertexColor(r, g, b, a) end
	end
	for i = 1, 4 do
		if inner[i] then inner[i]:SetVertexColor(r, g, b, a) end
	end
end

function Box.SetBorderColor(box, r, g, b, a)
	local edges, ring = box.edges, box.ring
	for i = 1, 4 do
		if edges[i] then edges[i]:SetVertexColor(r, g, b, a) end
		if ring[i] then ring[i]:SetVertexColor(r, g, b, a) end
	end
end

function Box.Needed(cs)
	return cs.bg or cs.tint or cs.shadow or (cs.borderColor and (cs.borderWidth or 0) > 0) or cs.texture or cs.gradient
end

function Box.Apply(frame, cs, w, h)
	local box = frame.box
	if not box then
		if not Box.Needed(cs) then return end
		box = { frame = frame, fill = {}, edges = {}, ring = {}, inner = {} }
		box.fill[1] = tex(box, "BACKGROUND")
		frame.box = box
	end
	local px = UI.Pixel(frame)
	box.px = px
	local bw, n = 0, 0
	if cs.borderColor and (cs.borderWidth or 0) > 0 then
		n = max(1, floor(cs.borderWidth / px + 0.5))
		bw = n * px
	end
	local r = cs.radius or 0
	if r > 0 and w and h and w > 0 and h > 0 then r = min(r, floor(min(w, h) / 2)) end
	local sides = cs.borderSides
	if box.r ~= r or box.bw ~= bw or box.sides ~= sides then
		box.r, box.bw, box.sides = r, bw, sides
		geometry(box, r, bw, n, sides)
	end

	local bg = cs.bg
	local file = cs.texture
	if file ~= box.file then
		box.file = file
		box.fill[1]:SetTexture(file and UI.Media("statusbar", file) or WHITE)
	end
	local tint = cs.tint
	if bg or tint or file or cs.gradient then
		local c = bg or (tint and CLEAR) or UI.WHITE
		local cr, cg, cb, ca = c[1], c[2], c[3], c[4] or 1
		if tint then
			local ta = tint[4] or 1
			local k = ca + ta > 0 and ta / (ca + (1 - ca) * ta) or 0
			cr, cg, cb, ca = cr + (tint[1] - cr) * k, cg + (tint[2] - cg) * k, cb + (tint[3] - cb) * k, ca + (1 - ca) * ta
		end
		box.bgR, box.bgG, box.bgB, box.bgA = cr, cg, cb, ca
		Box.SetBg(box, cr, cg, cb, ca)
		local grad = cs.gradient
		if grad then
			local c1, c2 = UI.Style.Color(grad[2]) or c, UI.Style.Color(grad[3]) or c
			box.fill[1]:SetGradientAlpha(grad[1] or "VERTICAL", c1[1], c1[2], c1[3], c1[4] or 1, c2[1], c2[2], c2[3], c2[4] or 1)
		end
	else
		box.bgR, box.bgG, box.bgB, box.bgA = 0, 0, 0, 0
		Box.SetBg(box, 0, 0, 0, 0)
	end
	if bw > 0 then
		local c = cs.borderColor
		Box.SetBorderColor(box, c[1], c[2], c[3], c[4] or 1)
	end

	local sh = cs.shadow
	if sh then
		if not box.shadow then box.shadow = shadow(box) end
		local far = cs.shadowSize or SPREAD
		if box.spread ~= far then
			box.spread = far
			spread(box, far)
		end
		color(box.shadow, 9, sh == true and BLACK or sh)
		for i = 1, 9 do box.shadow[i]:Show() end
	else
		hide(box.shadow, 9)
	end
end

function Box.Reset(frame)
	local box = frame.box
	if not box then return end
	hide(box.fill, 3)
	hide(box.edges, 4)
	hide(box.ring, 4)
	hide(box.inner, 4)
	hide(box.shadow, 9)
	box.r, box.bw, box.sides = nil, nil, nil
end

UI.WHITE = UI.WHITE or { 1, 1, 1, 1 }

function UI.Media(kind, name)
	if strfind(name, "\\", 1, true) then return name end
	local LSM = LibStub("LibSharedMedia-3.0", true)
	return LSM and LSM:Fetch(kind, name, true) or (kind == "font" and STANDARD_TEXT_FONT or WHITE)
end
