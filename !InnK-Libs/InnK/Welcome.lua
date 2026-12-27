local DELAY = 8

local function Welcome()
	local names, seen = {}, {}
	for index = 1, GetNumAddOns() do
		local marker = GetAddOnMetadata(index, "X-InnK")
		if (marker == "Reborn" or marker == "1") and IsAddOnLoaded(index) then
			local name = GetAddOnMetadata(index, "X-InnK-Name") or GetAddOnInfo(index)
			if name and (name:match("_Options$") or name:match("_Dev$")) then name = nil end
			if name and name ~= "" and not seen[name] then
				seen[name] = true
				names[#names + 1] = name
			end
		end
	end

	if #names > 0 then
		table.sort(names)
		local ru = GetLocale() == "ruRU"
		local prefix = "|cff00bfffInnK|r |cffff4444»|r "
		local thanks = ru and "Спасибо за использование наших аддонов: " or "Thanks for using our addons: "
		local list = "|cffffb31a" .. table.concat(names, ", ") .. "|r"
		local invite = ru and "Другие аддоны в: -> " or "Find more addons on -> "
		local discord = "|cff9aedff|Hhttp:https://discord.gg/innk|h[Discord]|h|r"
		DEFAULT_CHAT_FRAME:AddMessage(prefix .. thanks .. list)
		DEFAULT_CHAT_FRAME:AddMessage(prefix .. invite .. discord)
	end
	InnKLibsWelcomeAt = nil
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_LOGOUT")
events:SetScript("OnEvent", function(self, event, initialLogin, reloadingUI)
	self:UnregisterAllEvents()
	local now = GetTime()
	if event == "PLAYER_LOGOUT" then
		InnKLibsWelcomeAt = InnKLibsWelcomeAt or now + DELAY
		return
	end

	if initialLogin then
		InnKLibsWelcomeAt = now + DELAY
	elseif not reloadingUI or type(InnKLibsWelcomeAt) ~= "number" then
		return
	end
	local remaining = math.max(0.1, math.min(DELAY, InnKLibsWelcomeAt - now))
	C_Timer.After(remaining, Welcome)
end)
