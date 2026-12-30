local name, ns = ...

-- An enabled standalone installation loads first via OptionalDeps. It owns
-- the session until it is removed, including its event loop and SavedVariables.
if InnKFW and IsAddOnLoaded("InnK-FW") then
	ns.legacy = true
	-- SavedVariables are read after the TOC files. A separate key lets an
	-- existing package profile survive even if the old core is still enabled.
	local previous = InnKFWDB
	local frame = CreateFrame("Frame")
	frame:RegisterEvent("ADDON_LOADED")
	frame:SetScript("OnEvent", function(self, _, folder)
		if folder ~= name then return end
		self:UnregisterEvent("ADDON_LOADED")
		self:SetScript("OnEvent", nil)
		if InnKLibsFWDB == nil then InnKLibsFWDB = InnKFWDB end
		if previous then InnKFWDB = previous end
	end)
	print(GetLocale() == "ruRU"
		and "|cff66ccffInnK|r Отключите отдельные InnK-FW и InnK-FW_Options и перезагрузите интерфейс. Ядро теперь входит в !InnK-Libs."
		or "|cff66ccffInnK|r Disable standalone InnK-FW and InnK-FW_Options, then reload. The framework is now included in !InnK-Libs.")
	return
end

ns.name = "InnK-FW"
ns.path = name .. "\\FW\\"
ns.version = GetAddOnMetadata(name, "X-InnK-FW-Version")
ns.api = "0.1"
ns.compatible = {}
ns.pub = { frameNo = 0, now = GetTime() }

function ns.Owner(id)
	return { id = id, active = true }
end
ns.kernel = ns.Owner("InnKFW")

function ns.Print(text)
	DEFAULT_CHAT_FRAME:AddMessage("|cff66ccffInnKFW|r: " .. text)
end

local lazy = {
	elv = function() return ElvUI and ElvUI[1] end,
	faction = function() return (UnitFactionGroup("player")) end,
}

local version, build, _, interface = GetBuildInfo()
ns.Env = setmetatable({
	ui = _G.EditModeManagerFrame and "dfui" or "legacy",
	client = version,
	build = build,
	interface = interface,
	locale = GetLocale(),
	realm = GetRealmName(),
}, {
	__index = function(t, k)
		local get = lazy[k]
		local v = get and get()
		if v then rawset(t, k, v) end
		return v
	end,
})
