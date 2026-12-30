local ns = select(2, ...) or InnKFW._ns
if ns.legacy then return end

local UI = ns.UI
local Layout, Box = UI.Layout, UI.Box

local function measure(el, aw, ah)
	return Layout.modes[el.layout](el, aw, ah, false)
end

local function sized(el, w, h)
	local cs = el.cs
	if (cs.radius or 0) > 0 then Box.Apply(el.frame, cs, w, h) end
end

UI.Type("block", { frame = "Frame", layout = "column", measure = measure, sized = sized })
UI.Type("column", { base = "block" })
UI.Type("row", { base = "block", layout = "row" })
UI.Type("grid", { base = "block", layout = "grid" })
UI.Type("wrap", { base = "block", layout = "wrap" })
UI.Type("stack", { base = "block", layout = "stack" })
