local ns = select(2, ...) or InnKFW._ns
if ns.legacy then return end

local pairs, error, abs, floor = pairs, error, math.abs, math.floor
local GetCursorPosition, IsMouseButtonDown, IsShiftKeyDown, InCombatLockdown = GetCursorPosition, IsMouseButtonDown, IsShiftKeyDown, InCombatLockdown
local Modules, Scheduler = ns.Modules, ns.Scheduler
local L = ns.L

local UI = ns.UI

local SNAP, GRID = 6, 32
local KEYS = { LEFT = { -1, 0 }, RIGHT = { 1, 0 }, UP = { 0, 1 }, DOWN = { 0, -1 } }

local Movers = ns.Movers or { list = {}, picked = {} }
ns.Movers = Movers
local list, picked = Movers.list, Movers.picked

local M = Modules.New("InnKFW.Movers", { service = true, requires = { "InnKFW.UI" }, title = L["Movers"] })
Movers.module = M

local function center(f)
	local s = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
	local x, y = f:GetCenter()
	local px, py = UIParent:GetCenter()
	return x * s - px, y * s - py, f:GetWidth() * s, f:GetHeight() * s
end

local function put(rec, x, y)
	local f = rec.el.frame
	local s = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
	rec.x, rec.y = x, y
	f:ClearAllPoints()
	f:SetPoint("CENTER", UIParent, "CENTER", x / s, y / s)
end

local function commit(rec)
	local el = rec.el
	if not el.kind then return end
	local f = el.frame
	local s = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
	el:SetStyle({ anchor = { "CENTER", rec.x / s, rec.y / s } })
	local save = rec.opts.save
	if save then save.x, save.y = rec.x, rec.y end
	local h = rec.opts.onMove
	if h and rec.owner.active then Scheduler.call(rec.owner, h, el) end
end

local pos, size, best, dist = {}, {}, {}, {}
local mark = { {}, {} }
local others = {}

local function try(a, t, line, g1, g2, g3, g4)
	local d = abs(t - pos[a])
	if d >= dist[a] then return end
	best[a], dist[a] = t, d
	local m = mark[a]
	m.on, m.line, m[1], m[2], m[3], m[4] = true, line, g1, g2, g3, g4
end

local function snap(rec, x, y, w, h)
	mark[1].on, mark[2].on = false, false
	if IsShiftKeyDown() then return x, y end
	if Movers.grid then return floor(x / GRID + 0.5) * GRID, floor(y / GRID + 0.5) * GRID end
	local n = 0
	for _, other in pairs(list) do
		if other ~= rec and not picked[other] and other.handle and other.el.kind then
			n = n + 1
			local o = others[n] or {}
			others[n] = o
			o[1], o[2], o[3], o[4] = center(other.el.frame)
		end
	end
	pos[1], pos[2], size[1], size[2] = x, y, w, h
	best[1], best[2], dist[1], dist[2] = x, y, SNAP, SNAP
	for a = 1, 2 do
		local b = 3 - a
		local s = size[a] / 2
		try(a, 0, 0)
		for i = 1, n do
			local o = others[i]
			local lo, hi = o[a] - o[a + 2] / 2, o[a] + o[a + 2] / 2
			try(a, o[a], o[a])
			try(a, lo + s, lo)
			try(a, hi - s, hi)
			try(a, lo - s, lo)
			try(a, hi + s, hi)
			if abs(o[b] - pos[b]) < (o[b + 2] + size[b]) / 2 then
				for j = 1, n do
					local c = others[j]
					local gap = c[a] - c[a + 2] / 2 - hi
					if j ~= i and gap > 0 and abs(c[b] - pos[b]) < (c[b + 2] + size[b]) / 2 then
						local far = c[a] + c[a + 2] / 2
						try(a, far + gap + s, nil, hi, hi + gap, far, far + gap)
						try(a, lo - gap - s, nil, lo - gap, lo, hi, hi + gap)
						if gap > s * 2 then
							local mid = hi + gap / 2
							try(a, mid, nil, hi, mid - s, mid + s, hi + gap)
						end
					end
				end
			end
		end
	end
	return best[1], best[2]
end

local function guides(show)
	local f = Movers.guides
	if not f then
		if not show then return end
		f = CreateFrame("Frame", nil, UIParent)
		f:SetFrameStrata("TOOLTIP")
		f:SetAllPoints(UIParent)
		f.t = {}
		for i = 1, 6 do
			f.t[i] = f:CreateTexture(nil, "OVERLAY")
			f.t[i]:SetTexture(ns.Media.white)
		end
		Movers.guides = f
	end
	local t = f.t
	for i = 1, 6 do t[i]:Hide() end
	if not show then return end
	local c = UI.Style.Color(M:UI().sheet:Get("accent")) or UI.WHITE
	local px = UI.Pixel(UIParent)
	local function bar(i, w, h, point, x, y)
		local line = t[i]
		line:SetVertexColor(c[1], c[2], c[3], 0.9)
		line:ClearAllPoints()
		line:SetPoint(point, UIParent, "CENTER", x, y)
		line:SetWidth(w)
		line:SetHeight(h)
		line:Show()
	end
	local tall, wide = UIParent:GetHeight(), UIParent:GetWidth()
	for a = 1, 2 do
		local m = mark[a]
		if m.on and m.line then
			if a == 1 then bar(1, px, tall, "CENTER", m.line, 0) else bar(2, wide, px, "CENTER", 0, m.line) end
		elseif m.on then
			for k = 0, 1 do
				local from, to = m[k * 2 + 1], m[k * 2 + 2]
				if a == 1 then
					bar(3 + k, to - from, px * 2, "LEFT", from, best[2])
				else
					bar(5 + k, px * 2, to - from, "BOTTOM", best[1], from)
				end
			end
		end
	end
end

local function shift(dx, dy)
	for rec in pairs(picked) do
		if rec.el.kind then
			put(rec, rec.x + dx, rec.y + dy)
			commit(rec)
		end
	end
end

local function dragging(f)
	local handle = f.el
	local rec = handle and handle.mover
	local d = Movers.drag
	if not (rec and d) then return f:SetScript("OnUpdate", nil) end
	if not IsMouseButtonDown("LeftButton") then
		f:SetScript("OnUpdate", nil)
		Movers.drag = nil
		guides(false)
		for one in pairs(picked) do commit(one) end
		return
	end
	local base = UIParent:GetEffectiveScale()
	local cx, cy = GetCursorPosition()
	local _, _, w, h = center(rec.el.frame)
	local nx, ny = snap(rec, d.x + (cx - d.cx) / base, d.y + (cy - d.cy) / base, w, h)
	guides(true)
	local dx, dy = nx - rec.x, ny - rec.y
	if dx == 0 and dy == 0 then return end
	for one in pairs(picked) do
		if one.el.kind then put(one, one.x + dx, one.y + dy) end
	end
end

local function pick(rec, add)
	if not add then
		for one in pairs(picked) do
			picked[one] = nil
			if one.handle and one.handle.kind then one.handle:SetState("selected", false) end
		end
	end
	picked[rec] = true
	if rec.handle and rec.handle.kind then rec.handle:SetState("selected", true) end
end

Movers.Pick, Movers.Shift, Movers.Snap = pick, shift, snap

UI.Type("moverhandle", {
	base = "block",
	mouse = true,
	down = function(el, button)
		local rec = el.mover
		if button == "RightButton" then
			local h = rec.opts.onMenu
			if h and rec.owner.active then Scheduler.call(rec.owner, h, rec.el) end
			return
		end
		if not picked[rec] then pick(rec, IsShiftKeyDown()) end
		local cx, cy = GetCursorPosition()
		Movers.drag = { x = rec.x, y = rec.y, cx = cx, cy = cy }
		el.frame:SetScript("OnUpdate", dragging)
	end,
	reset = function(el)
		el.frame:SetScript("OnUpdate", nil)
	end,
})

local function show(rec)
	local el = rec.el
	if not el.kind or (rec.handle and rec.handle.kind) then return end
	if el.dirty then UI.Layout.Run(el) end
	if not el.frame:GetCenter() then return end
	rec.x, rec.y = center(el.frame)
	local handle = UI.New(el.ui, "moverhandle", el, { class = "mover", tooltip = rec.opts.title or rec.key })
	handle.mover = rec
	UI.New(el.ui, "text", handle, { text = rec.opts.title or rec.key }, "mover/label")
	rec.handle = handle
end

local function hide(rec)
	local handle = rec.handle
	rec.handle = nil
	if handle and handle.kind then handle:Release() end
end

local function keys(on)
	local f = Movers.keyFrame
	if not f then
		f = CreateFrame("Frame", "InnKFWMoverKeys", UIParent)
		Movers.keyFrame = f
		for key, d in pairs(KEYS) do
			local b = CreateFrame("Button", "InnKFWMoverKey" .. key, f)
			b:SetScript("OnClick", function() shift(d[1], d[2]) end)
		end
	end
	if InCombatLockdown() then return end
	ClearOverrideBindings(f)
	if on then
		for key in pairs(KEYS) do SetOverrideBindingClick(f, true, key, "InnKFWMoverKey" .. key) end
	end
end

local function drop(name)
	local el = Movers[name]
	Movers[name] = nil
	if el and el.kind then el:Release() end
end

function Movers.SetGrid(on)
	Movers.grid = on and true or false
	drop("lines")
	if not (on and Movers.open) then return end
	local spec = { "stack", class = "movergrid", cover = 0 }
	local w, h = UIParent:GetWidth() / 2, UIParent:GetHeight() / 2
	for x = -floor(w / GRID) * GRID, w, GRID do
		spec[#spec + 1] = { "line", class = x == 0 and "gridmain gridv" or "gridv", vertical = true, anchor = { "CENTER", x, 0 } }
	end
	for y = -floor(h / GRID) * GRID, h, GRID do
		spec[#spec + 1] = { "line", class = y == 0 and "gridmain gridh" or "gridh", anchor = { "CENTER", 0, y } }
	end
	Movers.lines = M:UI():Build(UIParent, spec)
end

function Movers.Add(owner, key, el, opts)
	opts = opts or {}
	local id = owner.id .. ":" .. key
	local rec = { id = id, key = key, el = el, opts = opts, owner = owner }
	list[id] = rec
	local save = opts.save
	if save and save.x then
		local s = el.frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
		el:SetStyle({ anchor = { "CENTER", save.x / s, save.y / s } })
	end
	if Movers.open then show(rec) end
	return rec
end

function Movers.Remove(rec)
	hide(rec)
	picked[rec] = nil
	list[rec.id] = nil
end

local function toasts()
	local stack = UI.toasts
	local el = M:UI():Build(UIParent, {
		"block", class = "toastanchor", anchor = { stack.point, stack.rel or stack.point, stack.x, stack.y },
		{ "text", text = L["Notifications"] },
	})
	UI.Layout.Run(el)
	local rec
	rec = Movers.Add(M, "toasts", el, { title = L["Notifications"], onMove = function()
		local save = UI.module.db.profile.toasts
		save.x, save.y = rec.x, rec.y + (el.h or 0) / 2
		UI.PlaceToasts()
	end })
	Movers.anchor, Movers.anchorRec = el, rec
end

function Movers.Close()
	if not Movers.open then return end
	Movers.open, Movers.drag = nil, nil
	for _, rec in pairs(list) do hide(rec) end
	for rec in pairs(picked) do picked[rec] = nil end
	if Movers.anchorRec then Movers.Remove(Movers.anchorRec) end
	Movers.anchorRec = nil
	drop("anchor")
	drop("lines")
	drop("bar")
	guides(false)
	keys(false)
	if M.active then M:Off("PLAYER_REGEN_DISABLED") end
end

function Movers.Open(addon, grid)
	if InCombatLockdown() or not M.active then return false end
	Movers.Close()
	Movers.open = addon or true
	if not addon or addon == "InnKFW" then toasts() end
	for _, rec in pairs(list) do
		if not addon or rec.owner._k.addon.id == addon then show(rec) end
	end
	Movers.SetGrid(grid)
	Movers.bar = M:UI():Build(UIParent, {
		"row", class = "moverbar",
		{ "text", text = L["Movers"] },
		{ "check", text = L["Grid"], get = function() return Movers.grid end, set = function(_, on) Movers.SetGrid(on) end },
		{ "button", class = "primary", text = L["Done"], onClick = function() Movers.Close() end },
	})
	keys(true)
	M:On("PLAYER_REGEN_DISABLED", Movers.Close)
	return true
end

function M:OnDisable()
	Movers.Close()
end

function Modules.proto:Mover(key, el, opts)
	if not (self.active and self._k.man.uses["InnKFW.Movers"]) then error(L["InnKFW.Movers must be listed in requires"], 2) end
	return Movers.Add(self, key, el, opts)
end

if not Movers.hooked then
	Movers.hooked = true
	Modules.AddReleaser("movers", function(o)
		for _, rec in pairs(list) do
			if rec.owner == o then Movers.Remove(rec) end
		end
	end, function(o)
		local n = 0
		for _, rec in pairs(list) do
			if rec.owner == o and rec ~= Movers.anchorRec then n = n + 1 end
		end
		return n
	end)
end
