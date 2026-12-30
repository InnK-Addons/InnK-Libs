local ns = select(2, ...) or InnKFW._ns
if ns.legacy then return end

local pairs, error, InCombatLockdown = pairs, error, InCombatLockdown
local AfterCombat = ns.AfterCombat
local L = ns.L

local UI = ns.UI
local Layout = UI.Layout
local scripts = UI.scripts

local function rootOf(el)
	while el.parent do el = el.parent end
	return el
end

local function apply(el)
	if not el.kind then return end
	local attrs, f = el.attrs, el.frame
	local applied = el.applied
	if applied then
		for k in pairs(applied) do
			if not attrs or attrs[k] == nil then
				f:SetAttribute(k, nil)
				applied[k] = nil
			end
		end
	end
	if not attrs then return end
	if not applied then applied = {} el.applied = applied end
	for k, v in pairs(attrs) do
		if applied[k] ~= v then
			f:SetAttribute(k, v)
			applied[k] = v
		end
	end
end

local function setAttributes(el, attrs)
	el.attrs = attrs
	if InCombatLockdown() then
		AfterCombat.Add(UI.secureOwner, el, apply)
	else
		apply(el)
	end
end

local action = UI.Type("action", {
	base = "button",
	frame = "Button",
	template = "SecureActionButtonTemplate",
	pool = "SecureAction",
	secure = true,
	created = function(obj)
		obj:RegisterForClicks("AnyUp")
		obj:SetScript("OnEnter", scripts.OnEnter)
		obj:SetScript("OnLeave", scripts.OnLeave)
		obj:SetScript("OnMouseDown", scripts.OnMouseDown)
		obj:SetScript("OnMouseUp", scripts.OnMouseUp)
	end,
	set = { attrs = setAttributes },
	reset = function(el)
		el.attrs = nil
		apply(el)
	end,
})

action.SetAttributes = setAttributes

function UI.CheckSecure(ui, kind, parent)
	if not kind.secure then return end
	if not ui.owner._k.man.secure then error(L["a secure element needs secure = true in the module manifest"], 4) end
	if InCombatLockdown() then error(L["a secure element cannot be created in combat"], 4) end
	local root = parent and parent.kind and rootOf(parent)
	if root then
		if root.window then error(L["a secure element cannot live in a window, build a panel for it"], 4) end
		root.secure = true
	end
end

local function refresh(root)
	if root.kind then Layout.Dirty(root) end
end

function UI.DeferLayout(root)
	AfterCombat.Add(UI.secureOwner, root.frame, function() refresh(root) end)
end
