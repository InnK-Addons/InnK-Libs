local ns = select(2, ...) or InnKFW._ns
if ns.legacy then return end

local floor, max, min = math.floor, math.max, math.min
local InCombatLockdown = InCombatLockdown

local UI = ns.UI

local Layout = UI.Layout or { queue = {}, spare = {}, n = 0, gen = 0, modes = {} }
UI.Layout = Layout
local modes = Layout.modes

local function measure(el, aw, ah)
	if (not el.dirty or el.mGen == Layout.gen) and el.mAW == aw and el.mAH == ah then return el.mW, el.mH end
	local cs = el.cs
	local w, h = el.fw or cs.width, el.fh or cs.height
	if not (w and h) then
		local cw, ch = el.kind.measure(el, w or aw, h or ah)
		w, h = w or cw, h or ch
	end
	local lo, hi = cs.minWidth, cs.maxWidth
	if hi and w > hi then
		w = hi
		if not (el.fh or cs.height) then
			local _
			_, h = el.kind.measure(el, w, ah)
		end
	end
	if lo and w < lo then w = lo end
	lo, hi = cs.minHeight, cs.maxHeight
	if hi and h > hi then h = hi end
	if lo and h < lo then h = lo end
	el.mGen, el.mAW, el.mAH, el.mW, el.mH = Layout.gen, aw, ah, w, h
	return w, h
end
Layout.Measure = measure

local function outer(c, aw, ah)
	local s = c.cs.scale
	if s and s ~= 1 then
		local w, h = measure(c, aw and aw / s, ah and ah / s)
		return w * s, h * s
	end
	return measure(c, aw, ah)
end

local function size(c, w, h, px)
	local changed = c.w ~= w or c.h ~= h
	if changed then
		c.w, c.h = w, h
		local f = c.frame
		f:SetWidth(w)
		f:SetHeight(h)
	end
	if changed or c.dirty then
		local sized = c.kind.sized
		if sized then sized(c, w, h) end
		if c.children then modes[c.layout](c, w, h, true, px) end
	end
	c.dirty = false
end

local function move(c)
	local cs = c.cs
	local s = cs.scale or 1
	local f = c.frame
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", c.parent.host or c.parent.frame, "TOPLEFT", (c.x + (cs.offsetX or 0) + (c.ox or 0)) / s, (-c.y + (cs.offsetY or 0) + (c.oy or 0)) / s)
end

function Layout.Move(c)
	if not (c.x and c.parent) then return end
	if InCombatLockdown() and not c.kind.region and c.frame:IsProtected() then
		c.moveKey = c.moveKey or {}
		return ns.AfterCombat.Add(UI.secureOwner, c.moveKey, function() if c.kind then Layout.Move(c) end end)
	end
	move(c)
end

local function place(c, x, y, w, h, px)
	local x1, y1 = floor((x + w) / px + 0.5) * px, floor((y + h) / px + 0.5) * px
	x, y = floor(x / px + 0.5) * px, floor(y / px + 0.5) * px
	if c.x ~= x or c.y ~= y then
		c.x, c.y = x, y
		move(c)
	end
	local s = c.cs.scale or 1
	size(c, (x1 - x) / s, (y1 - y) / s, px / s)
end

Layout.Place = place

local FX = { LEFT = 0, TOPLEFT = 0, BOTTOMLEFT = 0, RIGHT = 1, TOPRIGHT = 1, BOTTOMRIGHT = 1 }
local FY = { TOP = 0, TOPLEFT = 0, TOPRIGHT = 0, BOTTOM = 1, BOTTOMLEFT = 1, BOTTOMRIGHT = 1 }

local function point(p)
	if p[4] then return p[1], p[2], p[3], p[4] end
	return p[1], p[1], p[2] or 0, p[3] or 0
end

local function anchor(el, c, px)
	local a = c.cs.anchor
	local f = c.frame
	local host = el and (el.host or el.frame) or f:GetParent()
	local ox, oy = c.ox or 0, c.oy or 0
	f:ClearAllPoints()
	c.x, c.y = nil, nil
	if type(a[2]) == "table" then
		local hw, hh = el and el.w, el and el.h
		if not el then
			local _
			_, _, hw, hh = host:GetRect()
			c.external = true
		end
		hw, hh = hw or 0, hh or 0
		local p1, r1, x1, y1 = point(a[1])
		local p2, r2, x2, y2 = point(a[2])
		f:SetPoint(p1, host, r1, x1 + ox, y1 + oy)
		f:SetPoint(p2, host, r2, x2 + ox, y2 + oy)
		local fx1, fx2, fy1, fy2 = FX[p1] or 0.5, FX[p2] or 0.5, FY[p1] or 0.5, FY[p2] or 0.5
		local w, h
		if fx1 == fx2 or fy1 == fy2 then w, h = measure(c, nil, nil) end
		if fx1 ~= fx2 then w = ((FX[r2] or 0.5) * hw + x2 - (FX[r1] or 0.5) * hw - x1) / (fx2 - fx1) end
		if fy1 ~= fy2 then h = ((FY[r2] or 0.5) * hh - y2 - (FY[r1] or 0.5) * hh + y1) / (fy2 - fy1) end
		return size(c, max(0, w), max(0, h), px)
	end
	local w, h = measure(c, nil, nil)
	if a[4] then
		f:SetPoint(a[1], host, a[2], a[3] + ox, a[4] + oy)
	else
		f:SetPoint(a[1], host, a[1], (a[2] or 0) + ox, (a[3] or 0) + oy)
	end
	c.x, c.y = nil, nil
	size(c, w, h, px / (c.cs.scale or 1))
end

local function anchored(el, px)
	local kids = el.children
	for i = 1, #kids do
		local c = kids[i]
		if not c.hidden and c.cs.anchor then anchor(el, c, px) end
	end
end

local function pads(cs)
	return cs.padT or 0, cs.padR or 0, cs.padB or 0, cs.padL or 0
end

local function flow(el, W, H, doPlace, px)
	local cs = el.cs
	local horiz = el.layout == "row"
	local pt, pr, pb, pl = pads(cs)
	local gap = cs.gap or 0
	local innerW, innerH = W and W - pl - pr, H and H - pt - pb
	local mainAvail, crossAvail = innerH, innerW
	if horiz then mainAvail, crossAvail = innerW, innerH end
	local kids = el.children
	local used, growSum, count, cross = 0, 0, 0, 0

	for i = 1, #kids do
		local c = kids[i]
		local ccs = c.cs
		if not c.hidden and not ccs.anchor then
			count = count + 1
			local mMain, mCross = (ccs.marginT or 0) + (ccs.marginB or 0), (ccs.marginL or 0) + (ccs.marginR or 0)
			if horiz then mMain, mCross = mCross, mMain end
			local g = ccs.grow
			if g and g > 0 and mainAvail then
				growSum = growSum + g
				used = used + mMain
				c.lm = nil
			else
				local limit = crossAvail and crossAvail - mCross
				local m, x
				if horiz then m, x = outer(c, nil, limit) else x, m = outer(c, limit, nil) end
				c.lm, c.lx = m, x
				used = used + m + mMain
				if x + mCross > cross then cross = x + mCross end
			end
		end
	end
	if count > 1 then used = used + gap * (count - 1) end
	local free = mainAvail and mainAvail - used or 0

	if growSum > 0 then
		for i = 1, #kids do
			local c = kids[i]
			local ccs = c.cs
			if not c.hidden and not ccs.anchor and not c.lm then
				local m = free > 0 and free * ccs.grow / growSum or 0
				local mCross = horiz and (ccs.marginT or 0) + (ccs.marginB or 0) or (ccs.marginL or 0) + (ccs.marginR or 0)
				local limit = crossAvail and crossAvail - mCross
				local x, _
				if horiz then _, x = outer(c, m, limit) else x = outer(c, limit, m) end
				c.lm, c.lx = m, x
				if x + mCross > cross then cross = x + mCross end
			end
		end
		free = 0
	end

	if not doPlace then
		local main = growSum > 0 and mainAvail or used
		if horiz then return main + pl + pr, cross + pt + pb end
		return cross + pl + pr, main + pt + pb
	end

	local pos, between = 0, 0
	local justify = cs.justify
	if free > 0 and justify then
		if justify == "center" then
			pos = free / 2
		elseif justify == "end" then
			pos = free
		elseif justify == "between" and count > 1 then
			between = free / (count - 1)
		end
	end
	local align = cs.align or (horiz and "center" or "stretch")
	for i = 1, #kids do
		local c = kids[i]
		local ccs = c.cs
		if not c.hidden and not ccs.anchor then
			local m, x = c.lm, c.lx
			local mA, mB, mC, mD = ccs.marginT or 0, ccs.marginB or 0, ccs.marginL or 0, ccs.marginR or 0
			if horiz then mA, mB, mC, mD = mC, mD, mA, mB end
			local a = ccs.alignSelf or c.kind.alignSelf or align
			local room = crossAvail - mC - mD
			local off = 0
			if a == "stretch" then
				local fixed = c.kind.rigid
				if horiz then fixed = fixed or c.fh or ccs.height else fixed = fixed or c.fw or ccs.width end
				if not fixed then x = room end
			elseif a == "center" then
				off = (room - x) / 2
			elseif a == "end" then
				off = room - x
			end
			if horiz then
				place(c, pl + pos + mA, pt + off + mC, m, x, px)
			else
				place(c, pl + off + mC, pt + pos + mA, x, m, px)
			end
			pos = pos + m + mA + mB + gap + between
		end
	end
	anchored(el, px)
	return W, H
end
modes.row, modes.column = flow, flow

modes.grid = function(el, W, H, doPlace, px)
	local cs = el.cs
	local pt, pr, pb, pl = pads(cs)
	local gap = cs.gap or 0
	local gapY = cs.gapY or gap
	local cols = max(1, cs.columns or 1)
	local kids = el.children
	local innerW = W and W - pl - pr
	local cell = innerW and (innerW - gap * (cols - 1)) / cols
	if not cell then
		cell = 0
		for i = 1, #kids do
			local c = kids[i]
			if not c.hidden and not c.cs.anchor then cell = max(cell, (outer(c, nil, nil))) end
		end
	end
	local rowH = cs.rowHeight
	local y, col, lineH, start, last = 0, 0, 0, 1, #kids
	for i = 1, last + 1 do
		local c = kids[i]
		if c and not c.hidden and not c.cs.anchor then
			c.lm, c.lx = outer(c, cell, nil)
			lineH = max(lineH, rowH or c.lx)
			col = col + 1
		end
		if col > 0 and (col == cols or i > last) then
			if doPlace then
				local k = 0
				for j = start, min(i, last) do
					local d = kids[j]
					local dcs = d.cs
					if not d.hidden and not dcs.anchor then
						local w = (d.kind.rigid or d.fw or dcs.width) and d.lm or cell
						local h = (d.kind.rigid or d.fh or dcs.height) and d.lx or lineH
						place(d, pl + k * (cell + gap), pt + y, w, h, px)
						k = k + 1
					end
				end
			end
			y = y + lineH + gapY
			col, lineH, start = 0, 0, i + 1
		end
	end
	if doPlace then
		anchored(el, px)
		return W, H
	end
	return W or cols * cell + gap * (cols - 1) + pl + pr, (y > 0 and y - gapY or 0) + pt + pb
end

modes.wrap = function(el, W, H, doPlace, px)
	local cs = el.cs
	local pt, pr, pb, pl = pads(cs)
	local gap = cs.gap or 0
	local gapY = cs.gapY or gap
	local kids = el.children
	local innerW = W and W - pl - pr
	local x, y, lineH, widest = 0, 0, 0, 0
	for i = 1, #kids do
		local c = kids[i]
		if not c.hidden and not c.cs.anchor then
			local cw, ch = outer(c, nil, nil)
			if innerW and cw > innerW then cw = innerW end
			if innerW and x > 0 and x + cw > innerW + 0.01 then
				x, y, lineH = 0, y + lineH + gapY, 0
			end
			if doPlace then place(c, pl + x, pt + y, cw, ch, px) end
			x = x + cw + gap
			widest = max(widest, x - gap)
			lineH = max(lineH, ch)
		end
	end
	if doPlace then
		anchored(el, px)
		return W, H
	end
	return W or widest + pl + pr, y + lineH + pt + pb
end

modes.stack = function(el, W, H, doPlace, px)
	local cs = el.cs
	local pt, pr, pb, pl = pads(cs)
	local kids = el.children
	local innerW, innerH = W and W - pl - pr, H and H - pt - pb
	local mw, mh = 0, 0
	for i = 1, #kids do
		local c = kids[i]
		local ccs = c.cs
		if not c.hidden and not ccs.anchor then
			local mx, my = (ccs.marginL or 0) + (ccs.marginR or 0), (ccs.marginT or 0) + (ccs.marginB or 0)
			local cw, ch = outer(c, innerW and innerW - mx, innerH and innerH - my)
			if doPlace then
				local w = (c.kind.rigid or c.fw or ccs.width) and cw or innerW - mx
				local h = (c.kind.rigid or c.fh or ccs.height) and ch or innerH - my
				local x, y = pl + (ccs.marginL or 0), pt + (ccs.marginT or 0)
				local a = ccs.alignSelf
				if a == "center" then
					x, y = pl + (innerW - w) / 2, pt + (innerH - h) / 2
				elseif a == "end" then
					x, y = pl + innerW - w - (ccs.marginR or 0), pt + (innerH - h) / 2
				elseif a == "middle" then
					y = pt + (innerH - h) / 2
				end
				place(c, x, y, w, h, px)
			end
			mw, mh = max(mw, cw + mx), max(mh, ch + my)
		end
	end
	if doPlace then
		anchored(el, px)
		return W, H
	end
	return W or mw + pl + pr, H or mh + pt + pb
end

function Layout.Queue(root)
	if root.queued then return end
	root.queued = true
	local n = Layout.n + 1
	Layout.n = n
	Layout.queue[n] = root
	UI.Wake()
end

function Layout.Dirty(el)
	while true do
		el.dirty, el.mGen = true, nil
		local parent = el.parent
		if not parent then return Layout.Queue(el) end
		el = parent
	end
end

function Layout.Run(root)
	local f = root.frame
	if not f:IsVisible() then return end
	if root.secure and InCombatLockdown() then return UI.DeferLayout(root) end
	Layout.gen = Layout.gen + 1
	local px = UI.Pixel(root.kind.region and f:GetParent() or f)
	if root.cs.anchor then return anchor(nil, root, px) end
	local w, h
	if root.external then
		w, h = f:GetWidth(), f:GetHeight()
	else
		w, h = measure(root, nil, nil)
		w, h = floor(w / px + 0.5) * px, floor(h / px + 0.5) * px
	end
	size(root, w, h, px)
end

function Layout.Flush()
	local n = Layout.n
	if n == 0 then return end
	local q = Layout.queue
	Layout.queue, Layout.spare, Layout.n = Layout.spare, q, 0
	for i = 1, n do
		local root = q[i]
		q[i] = nil
		root.queued = nil
		if root.kind and not root.parent then ns.Scheduler.call(root.owner, Layout.Run, root) end
	end
end
