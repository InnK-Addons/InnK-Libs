local ns = select(2, ...) or InnKFW._ns
if ns.legacy then return end

local type, pairs, tostring, sort = type, pairs, tostring, table.sort

local UI = ns.UI

local EMPTY = {}

local function byText(a, b)
	return a.text < b.text
end

local function items(el)
	local src = el.opts.items or el.opts.values
	if type(src) == "function" then src = src(el) end
	local out = {}
	if not src then return out end
	if #src > 0 then
		for i = 1, #src do
			local it = src[i]
			if type(it) == "table" then
				local value = it.value
				if value == nil then value = it[1] end
				out[i] = { value = value, text = tostring(it.text or it[2] or value), icon = it.icon, font = it.font, texture = it.texture }
			else
				out[i] = { value = it, text = tostring(it) }
			end
		end
	else
		for value, text in pairs(src) do out[#out + 1] = { value = value, text = tostring(text) } end
		sort(out, byText)
	end
	return out
end
UI.Items = items

local function fill(el)
	local list = items(el)
	for i = 1, #list do
		local it = list[i]
		local c = UI.New(el.ui, el.kind.itemType, el, { text = it.text, icon = it.icon })
		c.item, c.group = it, el
	end
	el.kind.refresh(el)
end

local function value(el, v)
	el.value = v
	el.kind.refresh(el)
end

UI.Type("segments", {
	base = "block",
	layout = "row",
	itemType = "segment",
	build = fill,
	refresh = function(el)
		local cur = UI.Read(el)
		local kids = el.children
		for i = 1, #kids do
			local c = kids[i]
			if c.item then c:SetState("selected", c.item.value == cur) end
		end
	end,
	set = { value = value },
})

UI.Type("segment", {
	base = "button",
	click = function(el)
		local group = el.group
		if group and group.kind then
			UI.Write(group, el.item.value)
			group:Refresh()
		end
		return true
	end,
})

UI.Type("tabs", { base = "segments", itemType = "tab" })
UI.Type("tab", { base = "segment" })

UI.Type("chips", {
	base = "block",
	layout = "wrap",
	itemType = "chip",
	build = fill,
	refresh = function(el)
		local cur = UI.Read(el) or EMPTY
		local kids = el.children
		for i = 1, #kids do
			local c = kids[i]
			if c.item then c:SetState("selected", cur[c.item.value] and true or false) end
		end
	end,
	set = { value = value },
})

UI.Type("chip", {
	base = "button",
	click = function(el)
		local group = el.group
		if not (group and group.kind) then return true end
		local new = {}
		for k, v in pairs(UI.Read(group) or EMPTY) do new[k] = v end
		new[el.item.value] = not new[el.item.value] or nil
		UI.Write(group, new)
		group:Refresh()
		return true
	end,
})

UI.Type("badge", {
	base = "block",
	layout = "row",
	set = {
		text = function(el, v) UI.Part(el, "label", "text"):Set("text", v) end,
	},
})

UI.Type("dot", { base = "block", rigid = true })

UI.Type("swatch", {
	base = "block",
	mouse = true,
	refresh = function(el)
		local c = UI.Read(el)
		if c then el:SetStyle({ bg = { c[1] or c.r or 1, c[2] or c.g or 1, c[3] or c.b or 1, c[4] or c.a or 1 } }) end
	end,
	build = function(el) el.kind.refresh(el) end,
	click = function(el)
		local opts = el.opts
		if opts.onClick or opts.picker == false then return false end
		local c = UI.Read(el) or UI.WHITE
		el.ui:ColorPicker({
			color = { c[1] or c.r or 1, c[2] or c.g or 1, c[3] or c.b or 1, c[4] or c.a or 1 },
			alpha = opts.opacity,
			onChange = function(r, g, b, a)
				if not el.kind then return end
				UI.Write(el, { r, g, b, a })
				el:Refresh()
			end,
		})
		return true
	end,
	set = { value = value },
})

local function current(el)
	local cur, list = UI.Read(el), items(el)
	for i = 1, #list do
		if list[i].value == cur then return list[i] end
	end
	return nil
end

UI.Type("dropdown", {
	base = "block",
	layout = "row",
	mouse = true,
	refresh = function(el)
		local it = current(el)
		el.label:Set("text", it and it.text or el.opts.placeholder or "")
	end,
	build = function(el)
		el.label = UI.New(el.ui, "text", el, { grow = 1 }, "dropdown/label")
		UI.New(el.ui, "icon", el, { icon = "down", size = 9 }, "dropdown/arrow")
		el.kind.refresh(el)
	end,
	click = function(el)
		local cur, list, menu = UI.Read(el), items(el), {}
		for i = 1, #list do
			local it = list[i]
			menu[i] = {
				text = it.text, icon = it.icon, font = it.font, texture = it.texture, checked = it.value == cur,
				onClick = function()
					if not el.kind then return end
					UI.Write(el, it.value)
					el:Refresh()
				end,
			}
		end
		el.ui:Menu(el, menu, { width = el.w })
		return false
	end,
	set = { value = value },
})
