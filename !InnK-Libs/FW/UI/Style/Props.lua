local ns = select(2, ...) or InnKFW._ns
if ns.legacy then return end

local type, pairs, tonumber, sub, format = type, pairs, tonumber, string.sub, string.format

local UI = ns.UI
local Style = UI.Style or {}
UI.Style = Style

local function set(list)
	local out = {}
	for i = 1, #list do out[list[i]] = true end
	return out
end

Style.COLOR = set({ "bg", "tint", "borderColor", "color", "shadow", "shadowText" })

Style.STATES = { hover = 1, focus = 2, selected = 3, expanded = 4.3, collapsed = 4.4, pending = 4.5, dragging = 4.6, pressed = 5, inactive = 6, disabled = 7 }

Style.INHERIT = { "color", "fontFace", "fontSize", "fontFlags", "shadowText" }

Style.GEO = set({
	"width", "height", "minWidth", "maxWidth", "minHeight", "maxHeight", "scale",
	"padT", "padR", "padB", "padL", "gap", "gapY", "align", "justify", "columns", "rowHeight",
	"grow", "marginT", "marginR", "marginB", "marginL", "alignSelf", "anchor",
	"fontFace", "fontSize", "fontFlags", "textWrap", "thickness",
})

Style.PLAIN = set({
	"bg", "tint", "borderColor", "borderWidth", "borderSides", "radius", "shadow", "shadowSize", "texture", "gradient",
	"fontFace", "fontSize", "fontFlags", "color", "textWrap", "textAlign", "shadowText",
	"width", "height", "minWidth", "maxWidth", "minHeight", "maxHeight", "scale",
	"padT", "padR", "padB", "padL", "gap", "gapY", "align", "justify", "columns", "rowHeight",
	"grow", "marginT", "marginR", "marginB", "marginL", "alignSelf", "anchor",
	"alpha", "offsetX", "offsetY", "strata", "thickness",
	"transition", "ease",
})

local function sides(out, key, v)
	local t, r, b, l
	if type(v) == "table" then
		if #v == 2 then
			t, r, b, l = v[1], v[2], v[1], v[2]
		else
			t, r, b, l = v[1], v[2], v[3], v[4]
		end
	else
		t, r, b, l = v, v, v, v
	end
	out[key .. "T"], out[key .. "R"], out[key .. "B"], out[key .. "L"] = t, r, b, l
end

Style.SHORT = {
	pad = function(out, v) sides(out, "pad", v) end,
	margin = function(out, v) sides(out, "margin", v) end,
	border = function(out, v)
		if not v then
			out.borderWidth = 0
		elseif type(v) == "table" and type(v[1]) ~= "number" then
			out.borderColor, out.borderWidth, out.borderSides = v[1], v[2] or 1, v[3]
		else
			out.borderColor, out.borderWidth = v, 1
		end
	end,
	font = function(out, v)
		if type(v) == "table" then
			out.fontFace, out.fontSize, out.fontFlags = v[1], v[2], v[3]
		else
			out.fontFace = v
		end
	end,
	offset = function(out, v)
		out.offsetX, out.offsetY = v[1], v[2]
	end,
	cover = function(out, v)
		local n = v == true and 0 or v
		out.anchor = { cover = n, { "TOPLEFT", -n, n }, { "BOTTOMRIGHT", n, -n } }
	end,
}

local PLAIN, SHORT, GEO = Style.PLAIN, Style.SHORT, Style.GEO

local function flat(raw, where, states, sgeo)
	local out = {}
	for k, v in pairs(raw) do
		local short = SHORT[k]
		if short then
			short(out, v)
		elseif PLAIN[k] then
			out[k] = v
		elseif states and type(v) == "table" then
			states[k], sgeo[k] = flat(v, where)
		else
			UI.Warn(format(ns.L["style %s: unknown property %s"], where, tostring(k)))
		end
	end
	for k in pairs(out) do
		if GEO[k] then return out, true end
	end
	return out, false
end

function Style.Compile(raw, where)
	local states, sgeo = {}, {}
	local base = flat(raw, where, states, sgeo)
	return { base = base, states = states, sgeo = sgeo }
end

local parsed = {}

local function hex(s)
	local c = parsed[s]
	if c ~= nil then return c end
	c = false
	local n = #s
	if (n == 7 or n == 9) and sub(s, 1, 1) == "#" then
		local r, g, b = tonumber(sub(s, 2, 3), 16), tonumber(sub(s, 4, 5), 16), tonumber(sub(s, 6, 7), 16)
		local a = n == 9 and tonumber(sub(s, 8, 9), 16) or 255
		if r and g and b and a then c = { r / 255, g / 255, b / 255, a / 255 } end
	end
	parsed[s] = c
	return c
end

function Style.Color(v)
	if type(v) == "string" then return hex(v) or nil end
	if type(v) ~= "table" then return nil end
	if type(v[1]) == "number" then return v end
	local base = Style.Color(v[1])
	if not base then return nil end
	return { base[1], base[2], base[3], (base[4] or 1) * (v[2] or 1) }
end

function UI.Warn(text)
	local seen = UI.warned
	if not seen then
		seen = {}
		UI.warned = seen
	end
	if seen[text] then return end
	seen[text] = true
	ns.Log.Add(UI.module, "warn", text)
end
