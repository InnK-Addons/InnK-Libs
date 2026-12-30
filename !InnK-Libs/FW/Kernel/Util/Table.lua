local _, ns = ...
if ns.legacy then return end

local type, pairs = type, pairs

local Util = {}
ns.Util = Util

-- В Reborn NaN может сравниваться равным нулю. Проверяем открытый интервал.
local huge = math.huge
function Util.Finite(v)
	return v > -huge and v < huge
end

function Util.CheckKey(key)
	if key == nil or (type(key) == "number" and not Util.Finite(key)) then
		error(ns.L["invalid task key"], 3)
	end
end

local function copy(t)
	if type(t) ~= "table" then return t end
	local r = {}
	for k, v in pairs(t) do r[k] = copy(v) end
	return r
end
Util.Copy = copy

function Util.Count(t)
	local n = 0
	for _ in pairs(t) do n = n + 1 end
	return n
end
