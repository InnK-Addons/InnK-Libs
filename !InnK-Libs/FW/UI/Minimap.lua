local ns = select(2, ...) or InnKFW._ns
if ns.legacy then return end

local type = type
local Scheduler = ns.Scheduler
local L = ns.L

local UI = ns.UI
local Ctor = UI.Ctor

UI.minimap = UI.minimap or {}
local buttons = UI.minimap

local function tooltip(rec, tip)
	local t = rec.opts.tooltip
	if type(t) == "function" then
		t(tip)
	elseif type(t) == "table" then
		tip:AddLine(t[1])
		for i = 2, #t do tip:AddLine(t[i], 1, 1, 1) end
	elseif t then
		tip:AddLine(t)
	end
end

function Ctor:MinimapButton(opts)
	local icon, broker = LibStub("LibDBIcon-1.0", true), LibStub("LibDataBroker-1.1", true)
	if not (icon and broker) then return nil end
	local owner = self.owner
	local name = opts.name or owner._k.addon.id
	local rec = buttons[name]
	if not rec then
		rec = {}
		rec.object = broker:NewDataObject(name, {
			type = "launcher",
			text = name,
			icon = opts.icon,
			OnClick = function(_, button)
				local o, h = rec.owner, rec.opts.onClick
				if h and o.active then Scheduler.call(o, h, button) end
			end,
			OnTooltipShow = function(tip) tooltip(rec, tip) end,
		})
		buttons[name] = rec
	end
	rec.owner, rec.opts, rec.save = owner, opts, opts.save or rec.save or {}
	if opts.icon then rec.object.icon = opts.icon end
	if icon:IsRegistered(name) then
		icon:Refresh(name, rec.save)
	else
		icon:Register(name, rec.object, rec.save)
	end
	if rec.save.hide then icon:Hide(name) else icon:Show(name) end
	owner:OnRelease(function() icon:Hide(name) end)
	rec.name = name
	return rec
end

function UI.MinimapShown(name, shown)
	local icon = LibStub("LibDBIcon-1.0", true)
	local rec = buttons[name]
	if not (icon and rec) then return end
	rec.save.hide = not shown
	if shown and rec.owner.active then icon:Show(name) else icon:Hide(name) end
end

function UI.CoreButton()
	local M = UI.module
	M:UI():MinimapButton({
		name = "InnKFW",
		icon = "Interface\\Icons\\INV_Misc_Gear_01",
		tooltip = { "InnKFW", L["Click to open the InnKFW window"] },
		onClick = function() UI.OpenSystem() end,
		save = M.db.profile.minimap,
	})
end
