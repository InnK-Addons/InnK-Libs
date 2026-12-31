-- LibSpellRange-1.0 by Cybeloras, GPL-3.0
-- https://www.curseforge.com/wow/addons/libspellrange-1-0
--- = Background =
-- Blizzard's IsSpellInRange API has always been very limited - you either must have the name of the spell, or its spell book ID. Checking directly by spellID is simply not possible.
-- Now, in Mists of Pandaria, Blizzard changed the way that many talents and specialization spells work - instead of giving you a new spell when leaned, they replace existing spells. These replacement spells do not work with Blizzard's IsSpellInRange function whatsoever; this limitation is what prompted the creation of this lib.
-- = Usage =
-- **LibSpellRange-1.0** exposes an enhanced version of IsSpellInRange that:
-- * Allows ranged checking based on both spell name and spellID.
-- * Works correctly with replacement spells that will not work using Blizzard's IsSpellInRange method alone.
--
-- @class file
-- @name LibSpellRange-1.0.lua

local major = "SpellRange-1.0"
local minor = 10020

assert(LibStub, format("%s requires LibStub.", major))

local Lib = LibStub:NewLibrary(major, minor)
if not Lib then return end

local tonumber = _G.tonumber
local strlower = _G.strlower
local wipe = _G.wipe
local type = _G.type

local GetSpellInfo = _G.GetSpellInfo
local GetSpellLink = _G.GetSpellLink
local GetSpellBookItemName = _G.GetSpellBookItemName
local GetSpellBookItemInfo = _G.GetSpellBookItemInfo
local GetSpellTabInfo = _G.GetSpellTabInfo
local GetNumSpellTabs = _G.GetNumSpellTabs
local HasPetSpells = _G.HasPetSpells

local GetSpellIDFromLink = C_SpellBook and C_SpellBook.GetSpellIDFromLink or function(link)
	return tonumber(link:match("spell:(%d+)") or "")
end

local IsSpellInRange = _G.IsSpellInRange
local SpellHasRange = _G.SpellHasRange

-- isNumber is basically a tonumber cache for maximum efficiency
Lib.isNumber = Lib.isNumber or setmetatable({}, {
	__mode = "kv",
	__index = function(t, i)
		local o = tonumber(i) or false
		t[i] = o
		return o
end})
local isNumber = Lib.isNumber

-- strlower cache for maximum efficiency
Lib.strlowerCache = Lib.strlowerCache or setmetatable(
{}, {
	__index = function(t, i)
		if not i then return end
		local o
		if type(i) == "number" then
			o = i
		else
			o = strlower(i)
		end
		t[i] = o
		return o
	end,
}) local strlowerCache = Lib.strlowerCache

-- Matches lowercase player spell names to their spellBookID
Lib.spellsByName_spell = Lib.spellsByName_spell or {}
local spellsByName_spell = Lib.spellsByName_spell

-- Matches player spellIDs to their spellBookID
Lib.spellsByID_spell = Lib.spellsByID_spell or {}
local spellsByID_spell = Lib.spellsByID_spell

-- Matches lowercase pet spell names to their spellBookID
Lib.spellsByName_pet = Lib.spellsByName_pet or {}
local spellsByName_pet = Lib.spellsByName_pet

-- Matches pet spellIDs to their spellBookID
Lib.spellsByID_pet = Lib.spellsByID_pet or {}
local spellsByID_pet = Lib.spellsByID_pet

local blacklistedIDs = {}

-- Updates spellsByName and spellsByID
local function IndexSlots(bookType, offset, count, spellsByName, spellsByID)
	for slot = offset + 1, offset + count do
		local kind, actionID = GetSpellBookItemInfo(slot, bookType)
		if (kind == "SPELL" or kind == "PETACTION") and not IsPassiveSpell(slot, bookType) then
			local name = GetSpellBookItemName(slot, bookType)
			if name then
				spellsByName[strlower(name)] = slot
				local id = actionID
				if kind == "PETACTION" and id then
					id = C_PetInfo.GetSpellForPetAction(id)
				end
				if id then spellsByID[id] = slot end
				local link = GetSpellLink(slot, bookType)
				local replacementID = link and GetSpellIDFromLink(link)
				if replacementID then spellsByID[replacementID] = slot end
			end
		end
	end
end

local function UpdateBook(bookType)
	local spellsByName = wipe(Lib["spellsByName_" .. bookType])
	local spellsByID = wipe(Lib["spellsByID_" .. bookType])
	if bookType == "pet" then
		IndexSlots(bookType, 0, HasPetSpells() or 0, spellsByName, spellsByID)
	else
		for tab = 1, GetNumSpellTabs() do
			local _, _, offset, count, _, offSpecID = GetSpellTabInfo(tab)
			if offset and count and (not offSpecID or offSpecID == 0) then
				IndexSlots(bookType, offset, count, spellsByName, spellsByID)
			end
		end
	end
end

-- Handles updating spellsByName and spellsByID
if not Lib.updaterFrame then
	Lib.updaterFrame = CreateFrame("Frame")
end
Lib.updaterFrame:UnregisterAllEvents()
Lib.updaterFrame:RegisterEvent("LEARNED_SPELL_IN_TAB")
Lib.updaterFrame:RegisterEvent("SPELLS_CHANGED")
Lib.updaterFrame:RegisterEvent("ACTIVE_TALENT_GROUP_CHANGED")
Lib.updaterFrame:RegisterEvent("PET_BAR_UPDATE")
Lib.updaterFrame:RegisterUnitEvent("UNIT_PET", "player")
Lib.updaterFrame:RegisterEvent("PLAYER_ENTERING_WORLD")

local updatePlayer = true
local function DoUpdate(self)
	self:SetScript("OnUpdate", nil)
	wipe(blacklistedIDs)
	if updatePlayer then
		updatePlayer = nil
		UpdateBook("spell")
	end
	UpdateBook("pet")
end

local function UpdateSpells(self, event)
	if event == "PLAYER_ENTERING_WORLD" then
		Lib.updaterFrame:UnregisterEvent(event)
	end

	if event ~= "PET_BAR_UPDATE" and event ~= "UNIT_PET" then
		updatePlayer = true
	end
	self:SetScript("OnUpdate", DoUpdate)
end

Lib.updaterFrame:SetScript("OnEvent", UpdateSpells)
DoUpdate(Lib.updaterFrame)

--- Improved spell range checking function.
-- @name SpellRange.IsSpellInRange
-- @paramsig spell, unit
-- @param spell Name or spellID of a spell that you wish to check the range of. The spell must be a spell that you have in your spellbook or your pet's spellbook.
-- @param unit UnitID of the spell that you wish to check the range on.
-- @return Exact same returns as http://wowprogramming.com/docs/api/IsSpellInRange
-- @usage
-- -- Check spell range by spell name on unit "target"
-- local SpellRange = LibStub("SpellRange-1.0")
-- local inRange = SpellRange.IsSpellInRange("Stormstrike", "target")
--
-- -- Check spell range by spellID on unit "mouseover"
-- local SpellRange = LibStub("SpellRange-1.0")
-- local inRange = SpellRange.IsSpellInRange(17364, "mouseover")
function Lib.IsSpellInRange(spellInput, unit)
	if spellInput == nil then return end
	local id = isNumber[spellInput]
	if id then
		spellInput = id
		local spell = spellsByID_spell[spellInput]
		if spell then
			return IsSpellInRange(spell, "spell", unit)
		else
			spell = spellsByID_pet[spellInput]
			if spell then
				return IsSpellInRange(spell, "pet", unit)
			elseif not blacklistedIDs[spellInput] then
				spell = GetSpellInfo(spellInput)
				if spell then
					spell = strlowerCache[spell]
					if spellsByName_spell[spell] then
						local spellBookID = spellsByName_spell[spell]
						spellsByID_spell[spellInput] = spellBookID
						return IsSpellInRange(spellBookID, "spell", unit)
					elseif spellsByName_pet[spell] then
						local spellBookID = spellsByName_pet[spell]
						spellsByID_pet[spellInput] = spellBookID
						return IsSpellInRange(spellBookID, "pet", unit)
					end
				end

				blacklistedIDs[spellInput] = true
				return
			end
		end
	else
		local lower = strlowerCache[spellInput]

		local spell = spellsByName_spell[lower]
		if spell then
			return IsSpellInRange(spell, "spell", unit)
		else
			spell = spellsByName_pet[lower]
			if spell then
				return IsSpellInRange(spell, "pet", unit)
			end
		end

		return IsSpellInRange(spellInput, unit)
	end
end

--- Improved SpellHasRange.
-- @name SpellRange.SpellHasRange
-- @paramsig spell
-- @param spell Name or spellID of a spell that you wish to check for a range. The spell must be a spell that you have in your spellbook or your pet's spellbook.
-- @return Exact same returns as http://wowprogramming.com/docs/api/SpellHasRange
-- @usage
-- -- Check if a spell has a range by spell name
-- local SpellRange = LibStub("SpellRange-1.0")
-- local hasRange = SpellRange.SpellHasRange("Stormstrike")
--
-- -- Check if a spell has a range by spellID
-- local SpellRange = LibStub("SpellRange-1.0")
-- local hasRange = SpellRange.SpellHasRange(17364)
function Lib.SpellHasRange(spellInput)
	if spellInput == nil then return end
	local id = isNumber[spellInput]
	if id then
		spellInput = id
		local spell = spellsByID_spell[spellInput]
		if spell then
			return SpellHasRange(spell, "spell")
		else
			spell = spellsByID_pet[spellInput]
			if spell then
				return SpellHasRange(spell, "pet")
			end
		end
	else
		local lower = strlowerCache[spellInput]

		local spell = spellsByName_spell[lower]
		if spell then
			return SpellHasRange(spell, "spell")
		else
			spell = spellsByName_pet[lower]
			if spell then
				return SpellHasRange(spell, "pet")
			end
		end

		return SpellHasRange(spellInput)
	end
end
