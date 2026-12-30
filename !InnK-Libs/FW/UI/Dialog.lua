local ns = select(2, ...) or InnKFW._ns
if ns.legacy then return end

local type, pairs, tremove = type, pairs, table.remove
local Scheduler = ns.Scheduler

local UI = ns.UI
local Ctor, Anim = UI.Ctor, UI.Anim

local EMPTY = {}

local function values(win)
	local out = {}
	for id, el in pairs(win.refs) do
		if el.kind then
			if el.GetText and el.edit then
				out[id] = el:GetText()
			elseif el.value ~= nil then
				out[id] = el.value
			end
		end
	end
	return out
end

function Ctor:Dialog(opts)
	local owner = self.owner
	local key = opts.key or "dialog"
	local old = self.windows and self.windows[key]
	if old then old:Destroy() end

	local win
	local function press(spec)
		local h = spec.onClick
		local keep
		if type(h) == "string" then
			keep = owner[h](owner, win, values(win))
		elseif h then
			keep = h(win, values(win))
		end
		if keep ~= false then win:Hide() end
	end

	local body = { "column", gap = 10 }
	if opts.title then body[#body + 1] = { "text", class = "title", text = opts.title } end
	if opts.text then body[#body + 1] = { "text", textWrap = true, text = opts.text } end
	local fields = opts.fields or EMPTY
	for i = 1, #fields do body[#body + 1] = fields[i] end
	local buttons = opts.buttons or { { text = OKAY, class = "primary" } }
	local row = { "row", gap = 8, justify = "end" }
	local primary
	for i = 1, #buttons do
		local spec = buttons[i]
		if spec.class == "primary" then primary = spec end
		row[#row + 1] = { "button", class = spec.class, text = spec.text, onClick = function() press(spec) end }
	end
	body[#body + 1] = row

	local shade = UI.New(self, "block", UIParent, { class = "shade", mouse = true })
	win = self:Window(key, {
		header = false, fit = true, class = "dialog", y = opts.y or 60, esc = opts.esc,
		style = { width = opts.width or 360 },
		onHide = function()
			if shade.kind then shade:Release() end
			local onClose = opts.onClose
			if onClose and owner.active then Scheduler.call(owner, onClose, win) end
			win:Destroy()
		end,
	}, body)
	win:Show()
	if primary and win.root then
		win.root.primary = function()
			if win.root and win.root.kind then press(primary) end
		end
	end
	return win
end

local Stack = UI.ToastStack or {}
UI.ToastStack = Stack
Stack.__index = Stack

local function newStack(opts)
	opts = opts or EMPTY
	return setmetatable({
		point = opts.point or "TOP", x = opts.x or 0, y = opts.y or -120,
		max = opts.max or 4, gap = opts.gap or 8, up = opts.grow == "up", items = {},
	}, Stack)
end

UI.toasts = UI.toasts or newStack()

function Anim.setters.toastY(el, y)
	el.sy = y
	local stack = el.stack
	local f = el.frame
	f:ClearAllPoints()
	f:SetPoint(stack.point, UIParent, stack.rel or stack.point, stack.x, stack.y + y)
end

function UI.PlaceToasts()
	local stack, save = UI.toasts, UI.module.db.profile.toasts
	if save.x then stack.rel, stack.x, stack.y = "CENTER", save.x, save.y end
	local items = stack.items
	for i = 1, #items do
		local el = items[i]
		if el.kind then Anim.setters.toastY(el, el.sy or 0) end
	end
end

function Stack:Arrange(instant)
	local items = self.items
	local y = 0
	for i = 1, #items do
		local el = items[i]
		if el.kind then
			if el.ty ~= y then
				local from = el.sy
				el.ty = y
				if instant or from == nil then
					Anim.Stop(el, "toastY")
					Anim.setters.toastY(el, y)
				else
					Anim.Start(el, "toastY", from, y, 0.2, "out")
				end
			end
			local step = (el.h or 60) + self.gap
			y = y + (self.up and step or -step)
		end
	end
end

function Stack:Remove(el)
	local items = self.items
	for i = #items, 1, -1 do
		if items[i] == el or not items[i].kind then tremove(items, i) end
	end
	if el.kind then el:Release() end
	self:Arrange()
end

function Stack:Close(el)
	if not el.kind or el.closing then return end
	el.closing = true
	local stack = self
	el:Animate({ alpha = 0 }, 0.2, "in", function() stack:Remove(el) end)
end

function Ctor:Toasts(opts)
	self.stack = newStack(opts)
	return self.stack
end

function Ctor:Toast(opts)
	local owner = self.owner
	local stack = self.stack or UI.toasts
	local items = stack.items
	for i = #items, 1, -1 do
		if not items[i].kind then tremove(items, i) end
	end
	while #items >= stack.max do stack:Remove(items[1]) end

	local el
	local spec = { "block", class = "toast " .. (opts.class or ""), mouse = true }
	if opts.title then spec[#spec + 1] = { "text", class = "title", text = opts.title } end
	if opts.text then spec[#spec + 1] = { "text", textWrap = true, text = opts.text } end
	local buttons = opts.buttons
	if buttons then
		local row = { "row", gap = 6, justify = "end" }
		for i = 1, #buttons do
			local b = buttons[i]
			row[#row + 1] = { "button", class = b.class, text = b.text, onClick = function()
				local h = b.onClick
				if h and owner.active then Scheduler.call(owner, h, el) end
				stack:Close(el)
			end }
		end
		spec[#spec + 1] = row
	end
	local duration = opts.duration or 5
	if duration > 0 then spec[#spec + 1] = { "bar", id = "timer", class = "toastbar" } end
	spec.onEnter = function() if el.refs.timer then Anim.Pause(el.refs.timer, "value", true) end end
	spec.onLeave = function() if el.kind and el.refs.timer then Anim.Pause(el.refs.timer, "value", false) end end
	spec.onClick = function()
		local h = opts.onClick
		if h and owner.active then Scheduler.call(owner, h, el) end
		stack:Close(el)
	end

	el = self:Build(UIParent, spec)
	el.stack = stack
	items[#items + 1] = el
	UI.Layout.Run(el)
	stack:Arrange()
	el.frame:SetAlpha(0)
	el.alpha = 0
	el:Animate({ alpha = 1 }, 0.2, "out")
	Anim.Start(el, "toastY", (el.ty or 0) + (stack.up and -24 or 24), el.ty or 0, 0.25, "out")
	if el.refs.timer then el.refs.timer:Start(duration, function() stack:Close(el) end) end
	return el
end
