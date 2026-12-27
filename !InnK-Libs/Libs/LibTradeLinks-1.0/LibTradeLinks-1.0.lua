local MAJOR, MINOR = "LibTradeLinks-1.0", 19903
local LibTradeLinks = LibStub:NewLibrary(MAJOR, MINOR)
if not LibTradeLinks then return end

LibTradeLinks.SKILL_ALCHEMY        = 171
LibTradeLinks.SKILL_BLACKSMITHING  = 164
LibTradeLinks.SKILL_COOKING        = 185
LibTradeLinks.SKILL_ENCHANTING     = 333
LibTradeLinks.SKILL_ENGINEERING    = 202
LibTradeLinks.SKILL_FIRSTAID       = 129
LibTradeLinks.SKILL_JEWELCRAFTING  = 755
LibTradeLinks.SKILL_LEATHERWORKING = 165
LibTradeLinks.SKILL_MINING         = 186
LibTradeLinks.SKILL_TAILORING      = 197
LibTradeLinks.SKILL_INSCRIPTION    = 773

local allSkills = {
	LibTradeLinks.SKILL_ALCHEMY,
	LibTradeLinks.SKILL_BLACKSMITHING,
	LibTradeLinks.SKILL_COOKING,
	LibTradeLinks.SKILL_ENCHANTING,
	LibTradeLinks.SKILL_ENGINEERING,
	LibTradeLinks.SKILL_FIRSTAID,
	LibTradeLinks.SKILL_JEWELCRAFTING,
	LibTradeLinks.SKILL_LEATHERWORKING,
	LibTradeLinks.SKILL_MINING,
	LibTradeLinks.SKILL_TAILORING,
	LibTradeLinks.SKILL_INSCRIPTION,
}
local builds, professions, skillsBySpell = {}, {}, {}
local blacklist, bopList = {}, {}

local function getBuild(build)
	return tonumber(build) or tonumber((select(2, GetBuildInfo())))
end

function LibTradeLinks:RegisterBuild(build)
	for i = 1, #builds do
		if builds[i] == build then return end
	end
	builds[#builds + 1] = build
	table.sort(builds, function(a, b) return a > b end)
end

function LibTradeLinks:GetBuildVersion()
	return unpack(builds)
end

function LibTradeLinks:SetBlackList(build, spells)
	blacklist[build] = spells
end

function LibTradeLinks:SetBoPList(build, spells)
	bopList[build] = spells
end

function LibTradeLinks:AddData(build, skillID, spellIDs, recipes)
	local skill = professions[skillID]
	if not skill then
		skill = { first = spellIDs[1], spells = {}, recipes = {} }
		professions[skillID] = skill
	end
	for _, id in pairs(spellIDs) do
		skill.spells[id] = id
		skillsBySpell[id] = skillID
	end
	if recipes then skill.recipes[build] = recipes end
end

function LibTradeLinks:GetSkillIds()
	return allSkills
end

function LibTradeLinks:GetSkillName(skillID)
	local skill = professions[skillID]
	return skill and GetSpellInfo(skill.first)
end

-- 5.4 links identify a character and a profession. The server supplies recipes
-- when the list is opened. Do not treat the trailing field as a recipe mask.
local function parse(link)
	if type(link) ~= "string" then return end
	local payload = link:match("|H(trade:[^|]+)|h") or link
	local guid, id = payload:match("^trade:(%x+):(%d+):%d+$")
	if guid then return tonumber(id), payload, guid end
end

function LibTradeLinks:GetSkillId(spell)
	if type(spell) == "string" then spell = parse(spell) end
	if not spell then return end
	local known = skillsBySpell[spell]
	if known then return known end
	-- Profession ranks share their localized name.
	local name = GetSpellInfo(spell)
	if name then
		for skillID, skill in pairs(professions) do
			if name == GetSpellInfo(skill.first) then
				skillsBySpell[spell] = skillID
				return skillID
			end
		end
	end
end

local function removeSpells(spells, ids)
	if ids then
		for _, id in pairs(ids) do spells[id] = nil end
	end
end

function LibTradeLinks:Purge(spells, purgeNonRecipe, purgeBoP, build)
	build = getBuild(build)
	if purgeNonRecipe then removeSpells(spells, blacklist[build]) end
	if purgeBoP then removeSpells(spells, bopList[build]) end
	return spells
end

-- Never expand headers or change the player's filters to collect recipes.
local function readRecipes(skillID)
	if not skillID or GetTradeSkillLineID() ~= skillID then return end
	if TradeSkillFilterBar and TradeSkillFilterBar:IsShown() then return end
	local count = GetNumTradeSkills()
	if not count or count == 0 then return end
	local recipes = {}
	for index = 1, count do
		local _, kind, _, expanded = GetTradeSkillInfo(index)
		if kind == "header" or kind == "subheader" then
			if not expanded then return end
		else
			local id = C_TradeSkillUI.GetRecipeIDForIndex(index)
			if not id then return end
			recipes[#recipes + 1] = id
		end
	end
	if #recipes > 0 then return recipes end
end

function LibTradeLinks:GetData(skillID, build)
	local skill = professions[skillID]
	if not skill then return end
	local registered = skill.recipes[getBuild(build)]
	if registered then return registered end
	if getBuild(build) == getBuild() then return readRecipes(skillID) end
end

-- Decode only the exact list returned by the client, never another character's
-- recipes or a saved pre-5.4 bitset. A missing list is not an empty profession.
function LibTradeLinks:Decode(link, purgeNonRecipe, purgeBoP, build)
	local spell, payload = parse(link)
	if not spell or getBuild(build) ~= getBuild() then return end
	local _, active = parse(GetTradeSkillListLink())
	if active ~= payload then return end
	local skillID = self:GetSkillId(spell) or GetTradeSkillLineID()
	local recipes = readRecipes(skillID)
	if not recipes then return end
	local spells = {}
	for _, id in ipairs(recipes) do spells[id] = 1 end
	return self:Purge(spells, purgeNonRecipe, purgeBoP, build), skillID, true
end

function LibTradeLinks:Encode(skillID, spells, skillLevel, skillMax, guid)
	local link = GetTradeSkillListLink()
	local spell, payload, owner = parse(link)
	if not spell or not skillID or GetTradeSkillLineID() ~= skillID then return end
	if guid and guid:gsub("^0[xX]", ""):lower() ~= owner:lower() then return end
	local _, rank, maxRank = GetTradeSkillLine()
	if (skillLevel and skillLevel ~= rank) or (skillMax and skillMax ~= maxRank) then return end
	if spells then
		local actual = self:Decode(link)
		if not actual then return end
		for id in pairs(actual) do if not spells[id] then return end end
		for id, present in pairs(spells) do if present and not actual[id] then return end end
	end
	return link, payload
end

function LibTradeLinks:GetSpecializationSpells(skillID)
	if type(skillID) == "string" then
		local id = parse(skillID)
		if id and self:GetSkillId(id) then return { [id] = id } end
		return
	end
	local skill = professions[skillID]
	return skill and skill.spells
end

function LibTradeLinks:DecodeOut(link, purgeNonRecipe, purgeBoP, build)
	local spells = self:Decode(link, purgeNonRecipe, purgeBoP, build)
	if not spells then return end
	ChatFrame1:AddMessage(link .. " contains:")
	local line = {}
	for id in pairs(spells) do
		line[#line + 1] = GetSpellLink(id) or tostring(id)
		if #line == 5 then
			ChatFrame1:AddMessage(table.concat(line, "; "))
			line = {}
		end
	end
	if #line > 0 then ChatFrame1:AddMessage(table.concat(line, "; ")) end
end
