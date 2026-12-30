local ns = select(2, ...) or InnKFW._ns
if ns.legacy then return end

local type, pairs, next, setmetatable = type, pairs, next, setmetatable
local max, min, floor, abs = math.max, math.min, math.floor, math.abs
local GetCursorPosition, IsMouseButtonDown = GetCursorPosition, IsMouseButtonDown

local UI = ns.UI
local Layout, Style = UI.Layout, UI.Style
local modes = Layout.modes

local EMPTY = {}
local WEAK = { __mode = "k" }
local BAR = 8

UI.frameScripts.ScrollFrame = {
	OnMouseWheel = function(self, delta)
		local el = self.el
		if el then el.kind.wheel(el, delta) end
	end,
}

local function follow(bar)
	local f = bar:GetParent()
	local el = f.el
	if not (el and IsMouseButtonDown("LeftButton")) then return bar:SetScript("OnUpdate", nil) end
	local view, total = el.h or 0, el.total or 0
	local room = view - f.thumb:GetHeight()
	if room <= 0 then return end
	local _, cy = GetCursorPosition()
	local y = (f:GetTop() or 0) - cy / f:GetEffectiveScale() - bar.grab
	el.offset = max(0, min(1, y / room)) * (total - view)
	el.kind.scrolled(el)
end

local function press(bar)
	local f = bar:GetParent()
	local el = f.el
	if not el then return end
	local view, th = el.h or 0, f.thumb:GetHeight()
	local _, cy = GetCursorPosition()
	local y = (f:GetTop() or 0) - cy / f:GetEffectiveScale()
	local top = (el.offset or 0) / max(1, (el.total or 0) - view) * (view - th)
	bar.grab = y >= top and y <= top + th and y - top or th / 2
	bar:SetScript("OnUpdate", follow)
	follow(bar)
end

local function grip(obj)
	local bar = CreateFrame("Frame", nil, obj)
	bar:SetWidth(BAR)
	bar:SetPoint("TOPRIGHT")
	bar:SetPoint("BOTTOMRIGHT")
	bar:EnableMouse(true)
	bar:SetScript("OnMouseDown", press)
	bar:Hide()
	obj.bar = bar
	return bar
end

local function created(obj)
	local content = CreateFrame("Frame", nil, obj)
	content:SetWidth(10)
	content:SetHeight(10)
	obj:SetScrollChild(content)
	obj:EnableMouseWheel(true)
	obj.content = content
	obj.thumb = obj:CreateTexture(nil, "OVERLAY")
	obj.thumb:SetTexture(ns.Media.white)
	obj.thumb:Hide()
	grip(obj)
end

local function paint(el)
	local cs = Style.Cached(el.sheet, "scroll/thumb", "block", EMPTY, EMPTY, false, "scroll/thumb")
	local c = cs.bg or UI.WHITE
	local thumb = el.frame.thumb
	thumb:SetVertexColor(c[1], c[2], c[3], c[4] or 1)
	thumb:SetWidth(cs.width or 4)
end

local function settle(el)
	local view, total = el.h or 0, el.total or 0
	local limit = max(0, total - view)
	local v = max(0, min(el.offset or 0, limit))
	el.offset = v
	local f = el.frame
	f:SetVerticalScroll(v)
	local thumb, bar = f.thumb, f.bar or grip(f)
	if limit <= 0 or view <= 0 then
		thumb:Hide()
		bar:Hide()
		return
	end
	local th = max(16, view * view / total)
	thumb:SetHeight(th)
	thumb:ClearAllPoints()
	thumb:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -(v / limit) * (view - th))
	thumb:Show()
	bar:Show()
end

local function reset(el)
	local f = el.frame
	f:SetVerticalScroll(0)
	f.thumb:Hide()
	if f.bar then
		f.bar:SetScript("OnUpdate", nil)
		f.bar:Hide()
	end
end

modes.scroll = function(el, W, H, doPlace, px)
	local _, h = modes.column(el, W and W - BAR, nil, false)
	if not doPlace then return W or 0, H or h end
	local content = el.host
	content:SetWidth(max(1, W - BAR))
	content:SetHeight(max(1, h))
	modes.column(el, W - BAR, h, true, px)
	el.total = h
	settle(el)
	return W, H
end

local scroll = UI.Type("scroll", {
	frame = "ScrollFrame",
	layout = "scroll",
	created = created,
	paint = paint,
	reset = reset,
	scrolled = settle,
	measure = function(el, aw, ah)
		return modes.scroll(el, aw, ah, false)
	end,
	build = function(el)
		el.host, el.offset = el.frame.content, 0
	end,
	wheel = function(el, delta)
		el.offset = (el.offset or 0) - delta * (el.opts.step or 40)
		settle(el)
	end,
})

function scroll:ScrollTo(offset)
	self.offset = offset
	settle(self)
end

local function nameOf(el, item)
	local row = el.opts.row
	if type(row) == "function" then return row(item) end
	return row
end

local function keyOf(el, item)
	local key = el.opts.key
	if key then return key(item) end
	return item
end

local function baseHeight(el, item)
	local rh = el.opts.rowHeight
	if type(rh) == "function" then return rh(item) end
	if rh then return rh end
	local comp = Style.Component(el.sheet, nameOf(el, item))
	return type(comp) == "table" and comp.height or 24
end

local function rebuild(el)
	local data, opts = el.data, el.opts
	local depth, key, items = opts.depth, opts.key, data
	local n = #data
	if depth then
		items, n = {}, 0
		local closed, sel = el.closed, el.selectedItem
		local hide, found
		for i = 1, #data do
			local item = data[i]
			local d = depth(item) or 0
			if not hide or d <= hide then
				hide = nil
				n = n + 1
				items[n] = item
				if item == sel then found = n end
				if closed[key and key(item) or item] then hide = d end
			end
		end
		if sel ~= nil then el.selected = found end
	elseif el.selectedItem ~= nil then
		local want, cur = keyOf(el, el.selectedItem), data[el.selected]
		if cur == nil or keyOf(el, cur) ~= want then
			el.selected, el.selectedItem = nil, nil
			for i = 1, n do
				if keyOf(el, data[i]) == want then
					el.selected, el.selectedItem = i, data[i]
					break
				end
			end
		end
	end
	el.items = items
	local rh = opts.rowHeight
	if rh == nil and type(opts.row) == "string" then rh = baseHeight(el) end
	local tall = el.tall
	local grown = next(tall) ~= nil
	local fixed = type(rh) == "number" and rh
	local gap = el.cs.gap or 0
	el.gap = gap
	if fixed and not grown then
		el.tops, el.rh, el.step, el.total = nil, rh, rh + gap, max(0, n * (rh + gap) - gap)
		return
	end
	local each = type(rh) == "function" and rh
	local tops, y = {}, 0
	for i = 1, n do
		tops[i] = y
		local item = items[i]
		local h = grown and tall[key and key(item) or item]
		if not h then h = fixed or each and each(item) or baseHeight(el, item) end
		y = y + h + gap
	end
	tops[n + 1] = y
	el.tops, el.rh, el.total = tops, fixed or 24, max(0, y - gap)
end

local function topOf(el, i)
	local tops = el.tops
	if tops then return tops[i] end
	return (i - 1) * el.step
end

local function indexAt(el, y)
	local tops = el.tops
	if not tops then return floor(y / el.step) + 1 end
	local lo, hi = 1, #tops - 1
	while lo < hi do
		local mid = floor((lo + hi + 1) / 2)
		if tops[mid] <= y then lo = mid else hi = mid - 1 end
	end
	return lo
end

local function park(el, index, row)
	el.rows[index] = nil
	row.hidden = true
	row.frame:Hide()
	local name = row.component or row.tname
	local free = el.free[name]
	if not free then
		free = {}
		el.free[name] = free
	end
	free[#free + 1] = row
end

local function bind(el, row, index, item)
	row.index, row.item = index, item
	if index % 2 == 0 then row:AddClass("alt") else row:RemoveClass("alt") end
	local key = keyOf(el, item)
	local depth, drag = el.opts.depth, el.drag
	row.depth = depth and depth(item) or 0
	row.expanded, row.collapsed = el.open[key] or false, el.closed[key] or false
	row:SetState("selected", el.selected == index)
	row:SetState("expanded", row.expanded)
	row:SetState("collapsed", row.collapsed)
	row:SetState("dragging", drag and drag.active and drag.index == index or false)
	row:SetState("hover", false)
	local update = row.update
	if update then update(row, item, index) end
end

local function update(el)
	local w, view = el.w, el.h
	if not w or not view then return end
	local items = el.items
	local n = #items
	el.host:SetWidth(max(1, w - BAR))
	el.host:SetHeight(max(1, el.total))
	settle(el)
	local offset = el.offset
	local first, last = max(1, indexAt(el, offset)), min(n, indexAt(el, offset + view - 0.01))
	local rows = el.rows
	for index, row in pairs(rows) do
		if index < first or index > last or row.item ~= items[index] then park(el, index, row) end
	end
	local px = el.px or UI.Pixel(el.frame)
	local grown
	for i = first, last do
		local row, item = rows[i], items[i]
		if not row then
			local name = nameOf(el, item)
			local free = el.free[name]
			row = free and free[#free]
			if row then
				free[#free] = nil
				row.hidden = nil
				row.frame:Show()
			else
				row = el.ui:New(name, el, EMPTY)
				row.list = el
				if not row.kind.region then row.frame:EnableMouse(true) end
			end
			rows[i] = row
			bind(el, row, i, item)
			local key = keyOf(el, item)
			if el.open[key] and not el.tall[key] then
				local _, h = Layout.Measure(row, w - BAR, nil)
				el.tall[key] = max(h, baseHeight(el, item))
				grown = true
			end
		end
		local top = topOf(el, i)
		Layout.Place(row, 0, top, w - BAR, topOf(el, i + 1) - top - el.gap, px)
	end
	if grown then
		rebuild(el)
		return update(el)
	end
	local empty = el.empty
	if empty then
		if n == 0 then
			empty.hidden = nil
			empty.frame:Show()
			Layout.Place(empty, 0, 0, w - BAR, view, px)
		else
			empty.hidden = true
			empty.frame:Hide()
		end
	end
end

local function relayout(el)
	for index, row in pairs(el.rows) do park(el, index, row) end
	rebuild(el)
	update(el)
end

local function insertAt(el)
	local f = el.frame
	local _, cy = GetCursorPosition()
	cy = cy / f:GetEffectiveScale()
	local y = (f:GetTop() or 0) - cy + el.offset
	local n = #el.items
	local at = n + 1
	if n > 0 and y < el.total then
		at = max(1, min(n, indexAt(el, max(0, y))))
		local top = topOf(el, at)
		if y - top > (topOf(el, at + 1) - top) / 2 then at = at + 1 end
	end
	return at, topOf(el, at) - el.gap / 2 - el.offset, cy
end

local function dropLine(el)
	local f = el.frame
	local line = f.dropLine
	if not line then
		line = f:CreateTexture(nil, "OVERLAY")
		line:SetTexture(ns.Media.white)
		line:SetHeight(2)
		f.dropLine = line
	end
	local cs = Style.Cached(el.sheet, "list/dropline", "block", EMPTY, EMPTY, false, "list/dropline")
	local c = cs.bg or UI.WHITE
	line:SetVertexColor(c[1], c[2], c[3], c[4] or 1)
	return line
end

local function finish(el, drop)
	local f, d = el.frame, el.drag
	f:SetScript("OnUpdate", nil)
	el.drag = nil
	if f.dropLine then f.dropLine:Hide() end
	if not d then return end
	if d.ghost and d.ghost.kind then d.ghost:Release() end
	local row = el.rows[d.index]
	if row then row:SetState("dragging", false) end
	if not (drop and d.active) then return end
	local at, from = insertAt(el), d.index
	if at == from or at == from + 1 then return end
	UI.Fire(el, "onDrop", { from = from, to = at > from and at - 1 or at, item = d.item, before = el.items[at] })
end

local function drag(f, elapsed)
	local el = f.el
	local d = el and el.drag
	if not d then return f:SetScript("OnUpdate", nil) end
	if not IsMouseButtonDown("LeftButton") then return finish(el, true) end
	local cx, cy = GetCursorPosition()
	if not d.active then
		if abs(cx - d.x) + abs(cy - d.y) < 8 then return end
		d.active = true
		local row = el.rows[d.index]
		if not row then return finish(el) end
		row.dragged = true
		row:SetState("dragging", true)
		local ghost = el.ui:New(row.component or row.tname, UIParent, EMPTY)
		ghost.depth, ghost.expanded, ghost.collapsed = row.depth, false, row.collapsed
		if ghost.update then ghost.update(ghost, d.item, d.index) end
		ghost:AddClass("ghost")
		ghost:SetStyle({ width = row.w, height = row.h, strata = "TOOLTIP" })
		ghost.frame:SetScale(f:GetEffectiveScale() / UIParent:GetEffectiveScale())
		d.ghost = ghost
	end
	local ghost = d.ghost
	local s = ghost.frame:GetEffectiveScale()
	ghost.frame:ClearAllPoints()
	ghost.frame:SetPoint("LEFT", UIParent, "BOTTOMLEFT", cx / s + 12, cy / s)
	local _, ly, y = insertAt(el)
	local line = dropLine(el)
	if ly < -1 or ly > (el.h or 0) + 1 then
		line:Hide()
	else
		line:ClearAllPoints()
		line:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 1 - ly)
		line:SetPoint("TOPRIGHT", f, "TOPRIGHT", -BAR, 1 - ly)
		line:Show()
	end
	local top, bottom = f:GetTop() or 0, f:GetBottom() or 0
	if y > top - 20 then
		el.offset = el.offset - 400 * elapsed
		update(el)
	elseif y < bottom + 20 then
		el.offset = el.offset + 400 * elapsed
		update(el)
	end
end

modes.list = function(el, W, H, doPlace, px)
	if not doPlace then return W or 0, H or 0 end
	el.px = px
	update(el)
	return W, H
end

local list = UI.Type("list", {
	frame = "ScrollFrame",
	layout = "list",
	created = created,
	paint = paint,
	reset = function(el)
		finish(el)
		reset(el)
	end,
	update = update,
	scrolled = update,
	measure = function(el, aw, ah)
		return aw or 0, ah or 0
	end,
	build = function(el, opts)
		el.host, el.offset = el.frame.content, 0
		el.data, el.rows, el.free = EMPTY, {}, {}
		el.closed = opts.collapsed or setmetatable({}, WEAK)
		el.open, el.tall = setmetatable({}, WEAK), setmetatable({}, WEAK)
		rebuild(el)
		if opts.empty then
			el.empty = UI.New(el.ui, "text", el, { text = opts.empty }, "list/empty")
			el.empty.hidden = true
			el.empty.frame:Hide()
		end
	end,
	wheel = function(el, delta)
		el.offset = (el.offset or 0) - delta * (el.opts.step or 3 * el.rh)
		update(el)
	end,
	grab = function(el, row)
		local x, y = GetCursorPosition()
		el.drag = { index = row.index, item = row.item, x = x, y = y }
		el.frame:SetScript("OnUpdate", drag)
	end,
	pick = function(el, row, button)
		el:Select(row.index)
		UI.Fire(el, "onClick", row.item)
		if button == "RightButton" then UI.Fire(el, "onMenu", row.item) end
	end,
	set = {
		data = function(el, data)
			el.data = data or EMPTY
			rebuild(el)
			update(el)
		end,
	},
})

function list:SetData(data)
	self.data = data or EMPTY
	relayout(self)
end

function list:Refresh()
	rebuild(self)
	for index, row in pairs(self.rows) do
		local item = self.items[index]
		if item ~= nil then bind(self, row, index, item) end
	end
	update(self)
end

function list:Select(index)
	local old = self.selected
	self.selected, self.selectedItem = index, index and self.items[index]
	local rows = self.rows
	if old and rows[old] then rows[old]:SetState("selected", false) end
	if index and rows[index] then rows[index]:SetState("selected", true) end
end

function list:ScrollTo(index)
	self.offset = topOf(self, max(1, min(#self.items + 1, index)))
	update(self)
end

function list:Toggle(item, closed)
	local key = keyOf(self, item)
	local set = self.closed
	if closed == nil then closed = not set[key] end
	set[key] = closed or nil
	relayout(self)
end

function list:Expand(item, open)
	local key = keyOf(self, item)
	local set = self.open
	if open == nil then open = not set[key] end
	set[key] = open or nil
	self.tall[key] = nil
	relayout(self)
end
