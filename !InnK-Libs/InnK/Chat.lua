local Chat = LibStub:GetLibrary("LibInnKChat-1.0")
local hooked = setmetatable({}, { __mode = "k" })
local groups = {
	SAY = true, YELL = true, CHANNEL = true, GUILD = true, OFFICER = true,
	PARTY = true, RAID = true, INSTANCE_CHAT = true, WHISPER = true,
	EMOTE = true, TEXT_EMOTE = true,
}

local function Decorate(text, source)
	if type(text) ~= "string" then return text end
	local start = text:find("|Hplayer:", 1, true)
	if not start then return text end

	local sender
	if source == "WIM" then
		sender = text:match("^|Hplayer:([^:|]+):%d+|h", start)
	else
		local name, group, target = text:match("^|Hplayer:([^:|]+):%-?%d+:([A-Z_]+)([^|]*)|h", start)
		if groups[group] and (target == "" or target:sub(1, 1) == ":") then
			sender = name
		elseif source == "ElvUI" then
			sender = text:match("^|Hplayer:([^:|]+):%-?%d+:%d+|h", start)
		end
	end

	local icon = Chat.GetIcon(sender)
	if not icon then return text end
	local prefix = text:sub(1, start - 1)
	if prefix:find([[\!InnK-Libs\InnK\ChatIcons\]], 1, true)
		or prefix:find([[\ElvUI\Core\Media\ChatLogos\]], 1, true) then
		return text
	end
	return prefix .. icon .. text:sub(start)
end

local function HookChatFrames()
	for _, name in ipairs(CHAT_FRAMES) do
		local frame = _G[name]
		if frame and frame ~= ChatFrame2 and not hooked[frame] and type(frame.AddMessage) == "function" then
			local addMessage = frame.AddMessage
			frame.AddMessage = function(self, text, ...)
				return addMessage(self, Decorate(text), ...)
			end
			hooked[frame] = true
		end
	end
end

local elvChat
local function ConnectElvUI()
	local engine = type(ElvUI) == "table" and ElvUI[1]
	local chat = engine and engine.Chat
	if not chat or elvChat then return end
	if type(chat.AddPluginIcons) == "function" then
		chat:AddPluginIcons(Chat.GetIcon)
	elseif type(chat.AddPluginMessageFilter) == "function" then
		chat:AddPluginMessageFilter(function(text) return Decorate(text, "ElvUI") end)
	else
		return
	end
	elvChat = chat
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:SetScript("OnEvent", function(self, event, addon)
	if event == "ADDON_LOADED" then
		if addon == "ElvUI" then ConnectElvUI() end
		return
	end

	self:UnregisterAllEvents()
	ConnectElvUI()
	if WIM and type(WIM.RegisterStringModifier) == "function" then
		WIM.RegisterStringModifier(function(text) return Decorate(text, "WIM") end)
	end
	if elvChat and elvChat.Initialized then return end
	HookChatFrames()
	hooksecurefunc("FCF_OpenTemporaryWindow", HookChatFrames)
	hooksecurefunc("FCF_OpenNewWindow", HookChatFrames)
end)
