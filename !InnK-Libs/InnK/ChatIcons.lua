local Chat = LibStub:NewLibrary("LibInnKChat-1.0", 10002)
if not Chat then return end

local MEDIA = [[Interface\AddOns\!InnK-Libs\InnK\ChatIcons\]]
local ELV_MEDIA = [[Interface\AddOns\ElvUI\Core\Media\ChatLogos\]]
local ELV_LOGOS = { ElvBlue = true, ElvPink = true, ElvRed = true }

local SIZE = {
	ElvBlue     = '13:25',
	kel         = 24,
	kel2        = 24,
	marazmat    = 24,
	meat        = '20:40',
	spokes      = 24,
	thorncrown  = 28,
	tokyo       = 24,
}

local SETS = {
	fxpw = 'ElvBlue ElvGreen ElvMelon ElvOrange ElvPink ElvPurple ElvRainbow ElvRed ElvYellow',
	pepe = 'pepeShy pepeLove pepeLove2 pepeWTF pepeHaha pepeSmile pepeSmile2 pepeKid pepeChrist',
}

local REALMS = {
	Sirus = {
		angrybird   = 'Pain Масстаунт',
		da1mon12    = 'Zippio Даймон Худший Shizenshi',
		fxpw        = 'Пьяная',
		gbutterfly  = 'Колючая Колючка',
		kaiden      = 'Kaiden',
		kel         = 'Хахантунчик Землетряска Капкрита',
		kel2        = 'Кель Скилуха Духовенство Манимэйкер Экзозайка',
		kirin       = 'Taumard Реинбоу Рейнбоу Рэинбоу Рэйнбоу',
		marazmat    = 'Marazmat Totemoffnet Дилетантище Нехоли',
		meat        = 'Miasii',
		pepe        = 'Cureit Root Выстрелбелка Наглость Тридвараз Тымолодец Lambargyni',
		spokes      = 'Andrewka Andrewkaa Spokes',
		thorncrown  = 'Kwxsq Lomael Mirias',
		tokyo       = 'Afkposlefk Горящий Планета Темныи Токио',
	},
	Neverest = {
		butterfly2 = 'Koluchka Беспокойная Калючка Колючка',
		pepe       = 'Murr',
		skull2     = 'Oldpain Pain Пеин Пейн Пэин',
	},
	Reborn = {
		pepe = 'Murr',
	},
	Soulseeker = {
		fxpw = 'Fxpw',
		pepe = 'Выстрелбелка',
	},
	x100 = {
		ElvPink = 'Крольчонак',
	},
	any = {
		fxpw = 'Шутка',
	},
}

local function RealmKey(realm)
	realm = realm:match("^Proxy%a*%s+(.+)$") or realm
	return strlower(realm:match("^(%a+%d*)") or realm)
end

local byRealm, sets, textures = {}, {}, {}
for realm, icons in pairs(REALMS) do
	local lookup = {}
	for icon, names in pairs(icons) do
		for name in names:gmatch("[^ ]+") do
			lookup[strlower(name)] = icon
		end
	end
	byRealm[RealmKey(realm)] = lookup
end

local function IsAvailable(icon)
	return not ELV_LOGOS[icon] or IsAddOnLoaded("ElvUI")
end

local function PickIcon(key)
	local group = SETS[key]
	if not group then return key end
	local pool = sets[key]
	if not pool then
		pool = {}
		for icon in group:gmatch("%S+") do
			if IsAvailable(icon) then
				pool[#pool + 1] = icon
			end
		end
		sets[key] = pool
	end
	return pool[math.random(#pool)]
end

local function Texture(icon, height)
	local cache = textures[icon]
	if not cache then
		cache = {}
		textures[icon] = cache
	end
	local key = height or 0
	if not cache[key] then
		local size = SIZE[icon] or 32
		local h, w = size, size
		if type(size) == "string" then
			h, w = size:match("^(%d+):(%d+)$")
		end
		if height then
			w = math.floor(w * height / h + 0.5)
			h = height
		end
		local path = ELV_LOGOS[icon] and ELV_MEDIA or MEDIA
		cache[key] = ("|T%s%s:%d:%d|t"):format(path, icon, h, w)
	end
	return cache[key]
end

local homeRealm
function Chat.GetIcon(sender, height)
	if type(sender) ~= "string" or sender == "" or sender:sub(1, 2) == "0x" then return end
	local name, realm = sender:match("^([^%-]+)%-(.+)$")
	realm = realm and RealmKey(realm)
	if not realm or realm == "wow" then
		name = name or sender
		if not homeRealm then
			local current = GetRealmName()
			if current and current ~= "" then homeRealm = RealmKey(current) end
		end
		realm = homeRealm
	end

	local lookup = byRealm[realm]
	name = strlower(name)
	local key = (lookup and lookup[name]) or byRealm.any[name]
	if key and IsAvailable(key) then return Texture(PickIcon(key), height) end
end
