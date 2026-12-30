local major = "AceGUI-3.0-SpellLoader"
local minor = 11002

local SpellLoader = LibStub:NewLibrary(major, minor)
if( not SpellLoader ) then return end

SpellLoader.predictors = SpellLoader.predictors or {}
SpellLoader.spellList = SpellLoader.spellList or {}
SpellLoader.spellsLoaded = SpellLoader.spellsLoaded or 0

local SPELLS_PER_RUN = 500
local TIMER_THROTTLE = 0.10
local spells, predictors = SpellLoader.spellList, SpellLoader.predictors

function SpellLoader:RegisterPredictor(frame)
	self.predictors[frame] = true
end

function SpellLoader:UnregisterPredictor(frame)
	self.predictors[frame] = nil
	if self.loader and not next(self.predictors) then self.loader:Hide() end
end

local function QueryPredictors()
	for predictor in pairs(predictors) do
		local editBox = predictor.obj and predictor.obj.editBox
		if editBox and editBox.HasFocus then
			if editBox:HasFocus() then predictor:Query() end
		elseif predictor:IsVisible() then
			predictor:Query()
		end
	end
end

function SpellLoader:StartLoading()
	if self.complete then return end
	if self.loader and self.loader:GetScript("OnUpdate") then
		self.loader:Show()
		return
	end

	local blacklist = {
		["Interface\\Icons\\Trade_Alchemy"] = true,
		["Interface\\Icons\\Trade_BlackSmithing"] = true,
		["Interface\\Icons\\Trade_BrewPoison"] = true,
		["Interface\\Icons\\Trade_Engineering"] = true,
		["Interface\\Icons\\Trade_Engraving"] = true,
		["Interface\\Icons\\Trade_Fishing"] = true,
		["Interface\\Icons\\Trade_Herbalism"] = true,
		["Interface\\Icons\\Trade_LeatherWorking"] = true,
		["Interface\\Icons\\Trade_Mining"] = true,
		["Interface\\Icons\\Trade_Tailoring"] = true,
		["Interface\\Icons\\Temp"] = true,
	}
		
	local timeElapsed, totalInvalid, currentIndex = 0, 0, 0
	self.loader = self.loader or CreateFrame("Frame")
	self.loader:Show()
	self.loader:SetScript("OnUpdate", function(self, elapsed)
		timeElapsed = timeElapsed + elapsed
		if( timeElapsed < TIMER_THROTTLE ) then return end
		timeElapsed = timeElapsed - TIMER_THROTTLE
		
		-- Load as many spells in
		for spellID=currentIndex + 1, currentIndex + SPELLS_PER_RUN do
			local name, rank, icon = GetSpellInfo(spellID)
			
			-- Pretty much every profession spell uses Trade_* and 99% of the random spells use the Trade_Engineering icon
			-- we can safely blacklist any of these spells as they are not needed. Can get away with this because things like
			-- Alchemy use two icons, the Trade_* for the actual crafted spell and a different icon for the actual buff
			-- Passive spells have no use as well, since they are well passive and can't actually be used
			if( name and not blacklist[icon] and rank ~= SPELL_PASSIVE ) then
				if not spells[spellID] then
					SpellLoader.spellsLoaded = SpellLoader.spellsLoaded + 1
					spells[spellID] = string.lower(name)
				end
				totalInvalid = 0
			else
				totalInvalid = totalInvalid + 1
			end
		end
		
		local refresh = currentIndex % 5000 == 0
		currentIndex = currentIndex + SPELLS_PER_RUN
		if totalInvalid >= 5000 then
			SpellLoader.complete = true
			self:Hide()
			self:SetScript("OnUpdate", nil)
		end
		if refresh or SpellLoader.complete then QueryPredictors() end
	end)
end

-- Replace the previous loader's callback without allocating a second frame.
if SpellLoader.loader then
	SpellLoader.loader:SetScript("OnUpdate", nil)
	if SpellLoader.loader:IsShown() and not SpellLoader.complete then SpellLoader:StartLoading() end
end