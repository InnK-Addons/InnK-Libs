local ns = select(2, ...) or InnKFW._ns
if ns.legacy then return end

local type, tinsert = type, table.insert
local GetCursorPosition, GetScreenWidth, GetScreenHeight = GetCursorPosition, GetScreenWidth, GetScreenHeight
local Scheduler = ns.Scheduler

local UI = ns.UI
local Layout = UI.Layout
local Ctor = UI.Ctor

local CATCHER = "InnKFWPopupCatcher"

local Popup = UI.Popup or { stack = {} }
UI.Popup = Popup
local stack = Popup.stack

function Popup.Place(el, anchor, side, gap)
	local f = el.frame
	local base = UIParent:GetEffectiveScale()
	local cursor = anchor == "cursor"
	local es = cursor and base or anchor:GetEffectiveScale()
	f:SetScale(es / base)
	Layout.Run(el)
	local w, h = (el.w or 0) * es, (el.h or 0) * es
	local sw, sh = GetScreenWidth() * base, GetScreenHeight() * base
	gap = (gap or 2) * es
	local x, y
	local l, b, aw, ah
	if not cursor then l, b, aw, ah = anchor:GetRect() end
	if not l then
		x, y = GetCursorPosition()
	else
		l, b, aw, ah = l * es, b * es, aw * es, ah * es
		if side == "right" then
			x, y = l + aw + gap, b + ah
			if x + w > sw then x = l - gap - w end
		elseif side == "left" then
			x, y = l - gap - w, b + ah
			if x < 0 then x = l + aw + gap end
		elseif side == "top" then
			x, y = l, b + ah + gap + h
			if y > sh then y = b - gap end
		else
			x, y = l, b - gap
			if y - h < 0 then y = b + ah + gap + h end
		end
	end
	if x + w > sw then x = sw - w end
	if x < 0 then x = 0 end
	if y > sh then y = sh end
	if y - h < 0 then y = h end
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / es, y / es)
end

local catcher = UI.catcher
if not catcher then
	catcher = CreateFrame("Button", CATCHER, UIParent)
	catcher:SetFrameStrata("FULLSCREEN")
	catcher:SetAllPoints(UIParent)
	catcher:RegisterForClicks("AnyUp")
	catcher:Hide()
	tinsert(UIMenus, CATCHER)
	UI.catcher = catcher
end
catcher:SetScript("OnClick", function() Popup.Close() end)
catcher:SetScript("OnHide", function() Popup.Close() end)

function Popup.Close(from)
	from = from or 1
	for i = #stack, from, -1 do
		local el = stack[i]
		stack[i] = nil
		if el.kind then
			local onClose = el.onClose
			el:Release()
			if onClose then onClose() end
		end
	end
	if #stack == 0 and catcher:IsShown() then catcher:Hide() end
end

function Popup.Prune()
	for i = #stack, 1, -1 do
		if not stack[i].kind then table.remove(stack, i) end
	end
	if #stack == 0 and catcher:IsShown() then catcher:Hide() end
end

function Popup.Open(el, anchor, side, level, gap)
	Popup.Close(level or 1)
	stack[#stack + 1] = el
	catcher:Show()
	Popup.Place(el, anchor, side, gap)
end

function Popup.IsOpen(anchor)
	local top = stack[1]
	return top and top.kind and top.anchor == anchor or false
end

function UI.HideTip()
	local tip = UI.tip
	UI.tip = nil
	if tip and tip.kind then tip:Release() end
end

function UI.Tip(el)
	local tip = el.opts.tooltip
	if tip == true then
		local inner = el.inner
		if not (inner and inner.truncated) then return end
		tip = inner.text
	elseif type(tip) == "function" then
		tip = tip(el)
	end
	if not tip or tip == "" then return end
	UI.HideTip()
	local body = type(tip) == "table" and tip or { "text", textWrap = true, text = tip }
	local root = el.ui:Build(UIParent, { "block", class = "tooltip", body })
	Popup.Place(root, el.frame, "top", 4)
	UI.tip = root
end

local function frameOf(anchor)
	if type(anchor) == "table" and anchor.kind then return anchor.frame end
	return anchor
end

function Ctor:Menu(anchor, items, opts)
	local level = opts and opts.level or 1
	local spec = { "block", class = "menu" }
	for i = 1, #items do
		local item = items[i]
		if item.divider then
			spec[#spec + 1] = { "line", class = "menu" }
		elseif item.title then
			spec[#spec + 1] = { "text", class = "menutitle", text = item.title }
		else
			spec[#spec + 1] = { "menuitem", item = item, level = level, disabled = item.disabled, class = item.danger and "danger" or nil }
		end
	end
	local root = self:Build(UIParent, spec)
	if opts and opts.width then root:SetStyle({ minWidth = opts.width }) end
	root.anchor, root.onClose = anchor, opts and opts.onClose
	Popup.Open(root, frameOf(anchor), opts and opts.side or "bottom", level)
	return root
end

UI.Type("menuitem", {
	base = "block",
	layout = "row",
	mouse = true,
	build = function(el, opts)
		local item = opts.item
		local slot = UI.New(el.ui, "stack", el, nil, "menuitem/slot")
		if item.icon then
			UI.New(el.ui, "icon", slot, { icon = item.icon, size = 12 }, "menuitem/icon")
		elseif item.checked then
			UI.New(el.ui, "icon", slot, { icon = "check", size = 10 }, "menuitem/mark")
		end
		local style = item.font and { fontFace = item.font } or nil
		UI.New(el.ui, "text", el, { text = item.text, grow = 1, style = style }, "menuitem/label")
		if item.texture then UI.New(el.ui, "block", el, { texture = item.texture }, "menuitem/sample") end
		if item.right then UI.New(el.ui, "text", el, { text = item.right }, "menuitem/right") end
		if item.items then UI.New(el.ui, "icon", el, { icon = "right", size = 9 }, "menuitem/arrow") end
	end,
	enter = function(el)
		local item, level = el.opts.item, el.opts.level
		if item.items then
			el.ui:Menu(el, item.items, { level = level + 1, side = "right" })
		else
			Popup.Close(level + 1)
		end
	end,
	click = function(el)
		local item = el.opts.item
		if item.items then return true end
		local owner, h = el.owner, item.onClick
		Popup.Close()
		if h and owner.active then Scheduler.call(owner, h, item) end
		return true
	end,
})
