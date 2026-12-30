local ns = select(2, ...) or InnKFW._ns
if ns.legacy then return end

local InCombatLockdown = InCombatLockdown
local Modules = ns.Modules
local L = ns.L

local UI = ns.UI or {}
ns.UI = UI

local M = Modules.New("InnKFW.UI", {
	service = true,
	title = L["Interface kit"],
	defaults = { profile = { minimap = { hide = true }, window = {}, recent = {}, toasts = {} } },
})
UI.module = M

function M:OnEnable()
	if UI.Elv then UI.Elv() end
	if UI.PlaceToasts then UI.PlaceToasts() end
	if UI.CoreButton then UI.CoreButton() end
end

function UI.LoadOptions()
	if not ns.Options.module then ns.Options.Load() end
	return true
end

-- A newer direct request can run during PLAYER_REGEN_ENABLED before the
-- previous combat callback, or before a deferred lifecycle callback.
local request = 0
local function open(tab, ticket)
	if ticket ~= request then return false end
	if InCombatLockdown() then
		ns.Print(L["the settings will open after combat"])
		ns.AfterCombat.Add(ns.kernel, "settings", function() open(tab, ticket) end)
		return false
	end
	UI.LoadOptions()
	local ready = Modules.Reconcile()
	if ticket ~= request then return false end
	local Options = ns.Options
	if not ready and not Options.module.active then
		-- Called from a lifecycle handler. The next frame will see the new module.
		ns.Scheduler.frame:Show()
		ns.Timers.Set(ns.kernel, "settings", 0, function() open(tab, ticket) end)
		return false
	end
	ns.Timers.Cancel(ns.kernel, "settings")
	if Options.Open(tab) then return true end
	if not ns.Addons.hasConsumers then ns.Scheduler.frame:Hide() end
	return false
end

function UI.OpenSystem(tab)
	request = request + 1
	return open(tab, request)
end
