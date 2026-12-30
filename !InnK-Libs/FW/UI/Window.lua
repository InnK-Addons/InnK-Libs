local ns = select(2, ...) or InnKFW._ns
if ns.legacy then return end

local setmetatable, tinsert, tremove, floor, max, min = setmetatable, table.insert, table.remove, math.floor, math.max, math.min
local GetCursorPosition, IsMouseButtonDown, IsAltKeyDown = GetCursorPosition, IsMouseButtonDown, IsAltKeyDown
local Scheduler = ns.Scheduler

local UI = ns.UI
local Layout, Ctor = UI.Layout, UI.Ctor

local ESC = "InnKFWEscCatcher"
local EMPTY = {}

local Win = UI.Win or { open = {} }
UI.Win = Win
local open = Win.open

local Window = UI.WindowProto or {}
UI.WindowProto = Window
Window.__index = Window

local function fire(win, name)
	local h = win.opts[name]
	local owner = win.ui.owner
	if h and owner.active then Scheduler.call(owner, h, win) end
end

local function alive(win)
	local root = win.root
	return root and root.kind and not root.hidden
end

local esc = UI.esc
if not esc then
	esc = CreateFrame("Frame", ESC, UIParent)
	esc:Hide()
	tinsert(UISpecialFrames, ESC)
	UI.esc = esc
end

local function closable()
	for i = #open, 1, -1 do
		if open[i].opts.esc ~= false then return open[i] end
	end
end

local function watch()
	Win.quiet = true
	if closable() then esc:Show() else esc:Hide() end
	Win.quiet = nil
end

esc:SetScript("OnHide", function()
	if Win.quiet or esc:IsShown() then return end
	Win.Prune()
	local top = closable()
	if top then top:Hide() end
	local M = UI.module
	if closable() and M.active then M:NextFrame("esc", watch) end
end)

local function states()
	local n = #open
	for i = 1, n do
		local root = open[i].root
		if root.kind then root:SetState("inactive", i ~= n) end
	end
end

local function drop(win)
	for i = #open, 1, -1 do
		if open[i] == win then tremove(open, i) end
	end
end

function Win.Prune()
	for i = #open, 1, -1 do
		if not alive(open[i]) then tremove(open, i) end
	end
	states()
	watch()
end

function Win.Activate(win)
	if open[#open] ~= win then
		drop(win)
		open[#open + 1] = win
		states()
	end
	if not UI.Locked(win.root) then win.root.frame:Raise() end
	watch()
end

function UI.Touch(el)
	while el.parent do el = el.parent end
	local win = el.window
	if win and open[#open] ~= win and alive(win) then Win.Activate(win) end
end

local function remember(win, quiet)
	local root = win.root
	local f = root.frame
	local px = UI.Pixel(f)
	local l, t = f:GetLeft(), f:GetTop()
	if not l then return end
	l, t = floor(l / px + 0.5) * px, floor(t / px + 0.5) * px
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l, t)
	f:SetUserPlaced(false)
	if quiet then return end
	local save = win.opts.save
	if save then
		save.x, save.y, save.w, save.h, save.scale = l, t, f:GetWidth(), f:GetHeight(), f:GetScale()
	end
	fire(win, "onMove")
end

local function place(win)
	local opts, f = win.opts, win.root.frame
	local save = opts.save
	f:ClearAllPoints()
	if save and save.x then
		f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", save.x, save.y)
	else
		f:SetPoint("CENTER", UIParent, "CENTER", opts.x or 0, opts.y or 0)
	end
end

local function moving(f)
	if IsMouseButtonDown("LeftButton") then return end
	f:SetScript("OnUpdate", nil)
	local root = f.el
	while root and root.parent do root = root.parent end
	if not root then return end
	root.frame:StopMovingOrSizing()
	if root.window then remember(root.window) end
end

UI.Type("window", {
	base = "block",
	mouse = true,
	reset = function(el)
		local f = el.frame
		f:StopMovingOrSizing()
		f:SetMovable(false)
		f:SetResizable(false)
		f:SetToplevel(false)
		f:SetClampedToScreen(false)
	end,
})

UI.Type("windowheader", {
	base = "block",
	layout = "row",
	mouse = true,
	down = function(el)
		local root = el
		while root.parent do root = root.parent end
		if not root.window or root.window.opts.movable == false or UI.Locked(root) then return end
		root.frame:StartMoving()
		el.frame:SetScript("OnUpdate", moving)
	end,
	reset = function(el)
		el.frame:SetScript("OnUpdate", nil)
	end,
})

local function preview(root, on)
	local box = UI.previewBox
	if not on then
		if box and box.kind then box:Release() end
		UI.previewBox = nil
		return nil
	end
	if not (box and box.kind) then
		box = UI.New(root.ui, "block", UIParent, { class = "windowpreview" })
		UI.previewBox = box
	end
	return box
end

local function scaling(f)
	local grip = f.el
	local root = grip and grip.parent
	if not root then return f:SetScript("OnUpdate", nil) end
	local rf = root.frame
	local base = UIParent:GetEffectiveScale()
	local s = rf:GetScale()
	local left, top = rf:GetLeft() * base * s, rf:GetTop() * base * s
	local w, h = rf:GetWidth(), rf:GetHeight()
	local opts = root.window.opts
	local cx = GetCursorPosition()
	local scale = max(opts.minScale or 0.6, min(opts.maxScale or 1.6, (cx - left) / (w * base)))
	scale = floor(scale * 20 + 0.5) / 20
	if IsMouseButtonDown("LeftButton") then
		local box = preview(root, true)
		local bf = box.frame
		bf:ClearAllPoints()
		bf:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left / base, top / base)
		bf:SetWidth(w * scale)
		bf:SetHeight(h * scale)
		return
	end
	f:SetScript("OnUpdate", nil)
	preview(root, false)
	rf:SetScale(scale)
	rf:ClearAllPoints()
	rf:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left / (base * scale), top / (base * scale))
	Layout.Dirty(root)
	remember(root.window)
end

local function sizing(f)
	if IsMouseButtonDown("LeftButton") then return end
	f:SetScript("OnUpdate", nil)
	local grip = f.el
	local root = grip and grip.parent
	if not root then return end
	root.frame:StopMovingOrSizing()
	remember(root.window)
end

UI.Type("windowgrip", {
	base = "block",
	mouse = true,
	down = function(el)
		local root = el.parent
		if UI.Locked(root) then return end
		local opts, f = root.window.opts, root.frame
		if opts.scalable and (not opts.resizable or IsAltKeyDown()) then
			el.frame:SetScript("OnUpdate", scaling)
			return
		end
		f:SetResizable(true)
		f:SetMinResize(opts.minWidth or 240, opts.minHeight or 160)
		f:StartSizing("BOTTOMRIGHT")
		el.frame:SetScript("OnUpdate", sizing)
	end,
	reset = function(el)
		el.frame:SetScript("OnUpdate", nil)
	end,
})

local function construct(win)
	local ui, opts = win.ui, win.opts
	local root = UI.New(ui, "window", UIParent, { class = opts.class, style = opts.style })
	root.window, root.external = win, not opts.fit
	win.root = root
	local f = root.frame
	local save = opts.save
	f:SetMovable(true)
	f:SetClampedToScreen(true)
	f:SetToplevel(true)
	f:SetScale(save and save.scale or opts.scale or 1)
	if not opts.fit then
		f:SetWidth(save and save.w or opts.width or 480)
		f:SetHeight(save and save.h or opts.height or 360)
	end
	place(win)
	if opts.header ~= false then
		local header = UI.New(ui, "windowheader", root, nil, "window/header")
		win.header = header
		win.title = UI.New(ui, "text", header, { text = win.caption or opts.title or "", grow = 1 }, "window/title")
		if opts.close ~= false then
			UI.New(ui, "button", header, { icon = "close", iconSize = 10, onClick = function() win:Hide() end }, "window/close")
		end
	end
	local body = UI.New(ui, "block", root, { grow = 1, layout = opts.layout or "stack", style = opts.body }, "window/body")
	win.body = body
	if win.tree then UI.Build(ui, body, win.tree, win.refs) end
	if opts.resizable or opts.scalable then UI.New(ui, "windowgrip", root, nil, "window/grip") end
	fire(win, "onBuild")
end

function Ctor:Window(key, opts, tree)
	local wins = self.windows
	if not wins then
		wins = {}
		self.windows = wins
	end
	local win = wins[key]
	if not win then
		win = setmetatable({ ui = self, key = key, refs = {} }, Window)
		wins[key] = win
	end
	if opts then win.opts = opts end
	if tree then win.tree = tree end
	win.opts = win.opts or EMPTY
	return win
end

function Window:IsShown()
	return alive(self) or false
end

function Window:Show()
	local root = self.root
	local fresh = not (root and root.kind)
	if fresh then
		if not self.ui.owner.active then return end
		self.refs = {}
		construct(self)
		root = self.root
	end
	root.hidden = nil
	root.frame:Show()
	if root.dirty then Layout.Run(root) end
	if fresh and not (self.opts.save and self.opts.save.x) then remember(self, true) end
	Win.Activate(self)
	fire(self, "onShow")
end

function Window:Hide()
	if not alive(self) then return end
	local root = self.root
	root.hidden = true
	root.frame:Hide()
	drop(self)
	states()
	watch()
	fire(self, "onHide")
end

function Window:Toggle()
	if alive(self) then self:Hide() else self:Show() end
end

function Window:SetTitle(text)
	self.caption = text
	local title = self.title
	if title and title.kind then title:SetText(text) end
end

function Window:Destroy()
	local root = self.root
	if root and root.kind then
		self:Hide()
		root:Release()
	end
	self.root = nil
end
