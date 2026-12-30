local ns = select(2, ...) or InnKFW._ns
if ns.legacy then return end

local STANDARD_TEXT_FONT = STANDARD_TEXT_FONT

local UI = ns.UI
local Media = ns.Media

local GRID = {
	"search", "add", "del", "down", "right", "globe", "server", "close",
	"chat", "invite", "who", "note", "folder", "people", "restore", "warn",
	"win", "check", "refresh", "gear", "back", "filter",
}
local CELL, PAD = 0.125, 4 / 256

local icons = {}
for i = 1, #GRID do
	local col, row = (i - 1) % 8, (i - 1 - (i - 1) % 8) / 8
	icons[GRID[i]] = { col * CELL + PAD, (col + 1) * CELL - PAD, row * CELL + PAD, (row + 1) * CELL - PAD }
end
UI.Atlas("core", Media.icons, icons)

UI.Sheet("core", {
	vars = {
		font = STANDARD_TEXT_FONT, text = "#ffffff", line = "#ffffff26",
		bg = "#1a1a1af2", raised = "#333333", sunken = "#111111", border = "#000000",
		accent = "#ffd100", onAccent = "#000000", ok = "#6ccb5f", warn = "#f2c14e", danger = "#ff6060",
		radius = 0, radiusSmall = 0, shadow = false, pad = 12, gap = 8,
	},
	text = { font = { "$font", 12 }, color = "$text" },
	line = { bg = "$line", thickness = 1 },
	button = {
		bg = "$raised", border = { "$border", 1 }, radius = "$radiusSmall", pad = { 0, 14 }, gap = 6, height = 28,
		justify = "center", transition = 0.12,
		hover = { tint = { "#ffffff", 0.08 } },
		pending = { border = { "$danger", 1 }, color = "$danger" },
		pressed = { tint = { "#000000", 0.2 } },
		disabled = { alpha = 0.4 },
	},
	["button/label"] = { pressed = { offset = { 1, -1 } } },
	["button/badge"] = { bg = "$accent", color = "$onAccent", border = { "$onAccent", 1 }, radius = 7, pad = { 1, 5 }, fontSize = 10, minWidth = 14 },
	["button.primary"] = { bg = "$accent", color = "$onAccent" },
	["button.danger"] = { border = { "$danger", 1 }, color = "$danger" },
	["button.ghost"] = { bg = false, border = false },
	toggle = {
		width = 36, height = 18, radius = 9, bg = "$raised", border = { "$border", 1 }, transition = 0.12,
		hover = { tint = { "#ffffff", 0.08 } },
		selected = { bg = "$accent" },
		disabled = { alpha = 0.4 },
	},
	["toggle/knob"] = {
		width = 12, height = 12, radius = 6, bg = "$text", anchor = { "LEFT", 3, 0 },
		selected = { bg = "$onAccent", anchor = { "RIGHT", -3, 0 } },
	},
	check = { gap = 8, disabled = { alpha = 0.4 } },
	["check/box"] = {
		width = 16, height = 16, radius = "$radiusSmall", bg = "$raised", border = { "$border", 1 }, transition = 0.12,
		hover = { tint = { "#ffffff", 0.08 } },
		selected = { bg = "$accent" },
	},
	["check/mark"] = { color = "$onAccent", alpha = 0, anchor = { "CENTER", 0, 0 }, selected = { alpha = 1 } },

	[".tooltip"] = { bg = "$bg", border = { "$border", 1 }, radius = "$radiusSmall", pad = { 5, 8 }, maxWidth = 280, strata = "TOOLTIP" },
	[".menu"] = { bg = "$bg", border = { "$border", 1 }, radius = "$radiusSmall", shadow = "$shadow", pad = 4, minWidth = 140, strata = "FULLSCREEN_DIALOG" },
	menuitem = {
		height = 24, pad = { 0, 8 }, gap = 6, radius = "$radiusSmall",
		hover = { tint = { "#ffffff", 0.1 } },
		disabled = { alpha = 0.4 },
	},
	["menuitem.danger"] = { color = "$danger" },
	["menuitem/slot"] = { width = 12, height = 12 },
	["menuitem/mark"] = { color = "$accent", anchor = { "CENTER", 0, 0 } },
	["menuitem/icon"] = { anchor = { "CENTER", 0, 0 } },
	["menuitem/right"] = { color = { "$text", 0.5 } },
	["menuitem/arrow"] = { color = { "$text", 0.5 } },
	["menuitem/sample"] = { width = 60, height = 10, bg = "$accent" },
	["line.menu"] = { margin = { 3, 4 } },
	["text.menutitle"] = { color = "$accent", fontSize = 10, margin = { 4, 8 } },

	segments = { gap = 0 },
	segment = {
		bg = "$raised", border = { "$border", 1 }, pad = { 0, 12 }, gap = 6, height = 26, justify = "center", transition = 0.12,
		color = { "$text", 0.7 },
		hover = { tint = { "#ffffff", 0.08 } },
		selected = { bg = "$accent", color = "$onAccent" },
	},
	tabs = { gap = 4 },
	tab = {
		pad = { 0, 10 }, gap = 6, height = 28, justify = "center", color = { "$text", 0.6 },
		border = { "$accent", 0, "b" },
		hover = { color = "$text" },
		selected = { color = "$text", border = { "$accent", 2, "b" } },
	},
	chips = { gap = 6 },
	chip = {
		bg = "$raised", radius = 11, pad = { 0, 10 }, gap = 6, height = 22, justify = "center", transition = 0.12,
		color = { "$text", 0.75 },
		hover = { tint = { "#ffffff", 0.1 } },
		selected = { bg = "$accent", color = "$onAccent" },
	},
	badge = { bg = "$accent", color = "$onAccent", radius = 8, pad = { 1, 6 }, fontSize = 10, minWidth = 16, justify = "center" },
	["badge.outline"] = { bg = false, border = { "$accent", 1 }, color = "$accent" },
	["badge.muted"] = { bg = "$raised", color = { "$text", 0.7 } },
	dot = { width = 8, height = 8, radius = 4, bg = "$ok" },
	["dot.warn"] = { bg = "$warn" },
	["dot.danger"] = { bg = "$danger" },
	["dot.off"] = { bg = { "$text", 0.3 } },
	swatch = { width = 22, height = 22, radius = "$radiusSmall", border = { "$border", 1 }, hover = { border = { "$accent", 1 } } },
	dropdown = {
		bg = "$sunken", border = { "$border", 1 }, radius = "$radiusSmall", pad = { 0, 8 }, gap = 6, height = 28, minWidth = 120,
		hover = { tint = { "#ffffff", 0.06 } },
		disabled = { alpha = 0.4 },
	},
	["dropdown/arrow"] = { color = { "$text", 0.6 } },

	input = {
		bg = "$sunken", border = { "$border", 1 }, radius = "$radiusSmall", pad = { 0, 8 }, gap = 6, height = 28, minWidth = 80,
		focus = { border = { "$accent", 1 } },
		disabled = { alpha = 0.4 },
	},
	["input/icon"] = { color = { "$text", 0.5 } },
	["input/area"] = { margin = { 5, 0 } },
	["input/hint"] = { color = { "$text", 0.4 } },
	stepper = { gap = 4 },
	["stepper/button"] = { width = 24, height = 24, pad = 0 },
	["stepper/value"] = { minWidth = 36, textAlign = "center" },
	slider = { gap = 8, minWidth = 120 },
	["slider/bar"] = { height = 16 },
	["slider/track"] = { height = 4, radius = 2, bg = "$raised", alignSelf = "middle" },
	["slider/fill"] = { height = 4, radius = 2, bg = "$accent", anchor = { "LEFT", 0, 0 } },
	["slider/thumb"] = { width = 12, height = 12, radius = 6, bg = "$accent", anchor = { "LEFT", 0, 0 }, hover = { tint = { "#ffffff", 0.2 } } },
	["slider/value"] = { minWidth = 30, textAlign = "right", color = { "$text", 0.7 } },

	bar = { height = 16, bg = "$sunken", border = { "$border", 1 }, pad = 1 },
	["bar/fill"] = { bg = "$accent" },
	["bar/label"] = { margin = { 0, 6 }, fontSize = 10, fontFlags = "OUTLINE" },
	["bar/right"] = { margin = { 0, 6 }, fontSize = 10, fontFlags = "OUTLINE", textAlign = "right" },
	cooldown = { width = 32, height = 32, border = { "$border", 1 }, pad = 1 },

	["scroll/thumb"] = { bg = { "$text", 0.25 }, width = 4 },
	["list/empty"] = { color = { "$text", 0.4 }, textAlign = "center" },
	["list/dropline"] = { bg = "$accent" },
	[".listrow"] = {
		pad = { 0, 8 }, gap = 8,
		hover = { tint = { "#ffffff", 0.08 } },
		selected = { tint = { "$accent", 0.25 } },
		dragging = { alpha = 0.35 },
	},
	[".ghost"] = { bg = "$raised", border = { "$accent", 1 }, radius = "$radiusSmall", alpha = 0.85 },

	window = {
		bg = "$bg", border = { "$border", 1 }, radius = "$radius", shadow = "$shadow", strata = "MEDIUM",
	},
	["window/header"] = { height = 32, pad = { 0, 6, 0, 12 }, gap = 6, border = { "$line", 1, "b" }, inactive = { alpha = 0.55 } },
	["window/title"] = { fontSize = 14 },
	["window/close"] = { bg = false, border = false, width = 22, height = 22, pad = 0 },
	["window/body"] = { pad = "$pad", gap = "$gap" },
	["window/grip"] = {
		width = 14, height = 14, anchor = { "BOTTOMRIGHT", -1, 1 },
		texture = "Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up", bg = { "$text", 0.35 },
		hover = { bg = "$accent" },
	},
	[".windowpreview"] = { border = { "$accent", 1 }, bg = { "$accent", 0.08 }, strata = "TOOLTIP" },
	[".dialog"] = { strata = "DIALOG", shadow = true },
	[".shade"] = { cover = 0, bg = "#00000073", strata = "DIALOG" },
	[".toast"] = {
		width = 280, bg = "$bg", border = { "$border", 1 }, radius = "$radius", shadow = "$shadow", pad = { 10, 12, 8, 12 }, gap = 6,
		strata = "HIGH",
		hover = { border = { "$accent", 1 } },
	},
	["bar.toastbar"] = { height = 2, border = false, pad = 0, bg = false },
	colorsv = { width = 196, height = 150 },
	colorhue = { width = 16, height = 150 },
	coloralpha = { width = 16, height = 150 },
	colorshow = { height = 38 },
	["swatch.mini"] = { width = 16, height = 16, radius = 0, selected = { border = { "$accent", 1 } } },
	["input.mini"] = { height = 20, pad = { 0, 5 }, minWidth = 0 },
	["button.mini"] = { height = 22, pad = { 0, 10 } },
	["text.pickerlabel"] = { color = { "$text", 0.5 }, fontSize = 10 },
	["text.pickerrow"] = { color = { "$text", 0.5 }, fontSize = 10, width = 56 },
	["text.pickernote"] = { color = "$accent", fontSize = 10, minHeight = 12 },
	[".pickertake"] = { bg = "$sunken", border = { "$border", 1 }, height = 20, pad = { 0, 8 }, gap = 6, hover = { border = { "$accent", 1 } } },
	[".pickerhead"] = { pad = { 0, 8 }, color = "$accent", fontSize = 10 },
	[".pickersource"] = { pad = { 0, 10, 0, 14 }, gap = 6 },
	[".pickerdot"] = { width = 11, height = 11 },
	[".mover"] = {
		cover = 0, bg = { "$accent", 0.2 }, border = { "$accent", 1 }, justify = "center", align = "center", strata = "DIALOG",
		hover = { bg = { "$accent", 0.35 } },
		selected = { bg = { "$accent", 0.5 } },
	},
	["mover/label"] = { fontSize = 10, shadowText = "#000000" },
	[".moverbar"] = { bg = "$bg", border = { "$accent", 1 }, pad = { 6, 12 }, gap = 14, anchor = { "TOP", 0, -30 }, strata = "DIALOG" },
	[".movergrid"] = { strata = "BACKGROUND" },
	["line.gridv"] = { bg = { "$text", 0.12 }, height = 4000 },
	["line.gridh"] = { bg = { "$text", 0.12 }, width = 6000 },
	["line.gridmain"] = { bg = { "$accent", 0.6 } },
	[".toastanchor"] = { width = 280, height = 60, bg = { "$accent", 0.12 }, border = { "$accent", 1 }, justify = "center", align = "center" },
	[".optionrow"] = { minHeight = 30, gap = 10, pad = { 0, 6 }, hover = { tint = { "#ffffff", 0.05 } } },
	[".optionbody"] = { pad = { 0, 0, 0, 12 } },
	["text.optionlabel"] = { disabled = { alpha = 0.4 } },
	["text.optiontitle"] = { color = "$accent", margin = { 10, 6, 2, 6 } },
	["text.optionnote"] = { color = { "$text", 0.6 }, margin = { 2, 6 } },
	[".alt"] = { tint = { "#ffffff", 0.03 } },
})

UI.Sheet("flat", {
	vars = {
		font = "Expressway", accent = "#FFC3A6", onAccent = "#111111",
		bg = "#1f1f24", surface = "#2a2a30", raised = "#34343c", sunken = "#17171b", border = "#000000",
		text = "#e0e0e0", line = "#ffffff14",
		ok = "#6ccb5f", warn = "#f2c14e", danger = "#ff9a8f",
		radius = 0, shadow = false, pad = 12, gap = 8,
	},
	text = { font = { "$font", 12 }, color = "$text" },
	["text.title"] = { font = { "$font", 14 } },
	["text.small"] = { font = { "$font", 10 } },
	["text.dim"] = { color = { "$text", 0.6 } },
	["text.faint"] = { color = { "$text", 0.4 } },
	["text.accent"] = { color = "$accent" },
	["text.ok"] = { color = "$ok" },
	["text.warn"] = { color = "$warn" },
	["text.danger"] = { color = "$danger" },
	line = { bg = "$line" },
	[".panel"] = { bg = "$bg", border = { "$border", 1 }, radius = "$radius", shadow = "$shadow", pad = "$pad", gap = "$gap" },
	[".card"] = { bg = "$surface", border = { "$border", 1 }, radius = "$radius", pad = 10, gap = 6 },
	[".raised"] = { bg = "$raised", radius = "$radius" },
})

UI.Sheet("soft", {
	extends = "flat",
	vars = {
		bg = "#202024f7", surface = "#2c2c31", raised = "#38383e", sunken = "#18181c", border = "#3c3c43",
		radius = 8, radiusSmall = 4, shadow = true,
	},
})

UI.Sheet("elv", { extends = "flat" })

local function rgba(c, a)
	return { c[1] or c.r or 0, c[2] or c.g or 0, c[3] or c.b or 0, a or c[4] or c.a or 1 }
end

function UI.Elv()
	local E = ns.Env.elv
	local media = E and E.media
	if not (media and media.backdropcolor and media.backdropfadecolor and media.bordercolor and media.rgbvaluecolor) then return end
	local over = UI.sheets.elv.over
	over.bg, over.surface = rgba(media.backdropfadecolor), rgba(media.backdropcolor, 1)
	over.border, over.accent = rgba(media.bordercolor, 1), rgba(media.rgbvaluecolor, 1)
	over.font = media.normFont
	UI.Invalidate(UI.sheets.elv)
end
