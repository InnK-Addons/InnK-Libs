local ns = select(2, ...) or InnKFW._ns
if ns.legacy then return end

local type, pcall, tinsert, tremove = type, pcall, table.insert, table.remove
local Scheduler = ns.Scheduler
local L = ns.L

local UI = ns.UI
local Layout = UI.Layout

local function call(el, h)
	local owner = el.owner
	if type(h) == "string" then return owner[h](owner, el) end
	return h(el)
end

function UI.Read(el)
	local get = el.opts.get
	if get == nil then return el.value end
	local ok, v = pcall(call, el, get)
	if ok then return v end
	ns.Fault(el.owner, v)
	return el.value
end

function UI.Write(el, value)
	el.value = value
	local set = el.opts.set
	if set and el.owner.active then Scheduler.call(el.owner, set, el, value) end
	UI.Fire(el, "onChange", value)
end

local function part(el, name, tname, opts, index)
	local p = el[name]
	if p and p.kind then return p end
	p = UI.New(el.ui, tname, el, opts, el.tname .. "/" .. name)
	el[name] = p
	local kids = el.children
	if index and index < #kids then
		tremove(kids)
		tinsert(kids, index, p)
	end
	Layout.Dirty(el)
	return p
end
UI.Part = part

local function label(el)
	return part(el, "label", "text", nil, el.glyph and el.glyph.kind and 2 or 1)
end

local function disarm(el)
	if not el.armed then return end
	el.armed = nil
	el:SetState("pending", false)
	label(el):Set("text", el.caption)
end

UI.Type("button", {
	base = "block",
	layout = "row",
	mouse = true,
	secureKind = "action",
	build = function(el, opts)
		if opts.icon then part(el, "glyph", "icon", { size = opts.iconSize or 14 }) end
		if opts.text then label(el) end
	end,
	click = function(el)
		local confirm = el.opts.confirm
		if not confirm then return false end
		if el.armed then
			disarm(el)
			return false
		end
		el.armed = true
		el:SetState("pending", true)
		label(el):Set("text", confirm == true and L["Sure?"] or confirm)
		return true
	end,
	leave = disarm,
	set = {
		text = function(el, v)
			el.caption = v
			if not el.armed then label(el):Set("text", v) end
		end,
		icon = function(el, v)
			part(el, "glyph", "icon", { size = el.opts.iconSize or 14 }, 1):Set("icon", v)
		end,
		badge = function(el, v)
			local b = el.badge
			if v == nil or v == false then
				if b and b.kind then b:Hide() end
				return
			end
			b = part(el, "badge", "block")
			if not (b.text and b.text.kind) then b.text = UI.New(el.ui, "text", b) end
			b.text:Set("text", v)
			b:Show()
		end,
	},
})

local function refresh(el)
	el:SetState("selected", UI.Read(el) and true or false)
end

local function flip(el)
	UI.Write(el, not UI.Read(el))
	refresh(el)
	return false
end

UI.Type("toggle", {
	base = "block",
	layout = "stack",
	mouse = true,
	refresh = refresh,
	click = flip,
	build = function(el)
		part(el, "knob", "block")
		refresh(el)
	end,
	set = {
		value = function(el, v)
			el.value = v
			refresh(el)
		end,
	},
})

UI.Type("check", {
	base = "block",
	layout = "row",
	mouse = true,
	refresh = refresh,
	click = flip,
	build = function(el)
		local box = part(el, "box", "stack")
		el.mark = UI.New(el.ui, "icon", box, { icon = "check", size = 10 }, "check/mark")
		refresh(el)
	end,
	set = {
		value = function(el, v)
			el.value = v
			refresh(el)
		end,
		text = function(el, v)
			part(el, "label", "text"):Set("text", v)
		end,
	},
})
