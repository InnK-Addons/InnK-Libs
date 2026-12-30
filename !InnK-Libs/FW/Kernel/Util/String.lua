local _, ns = ...
if ns.legacy then return end

local gsub, find, sub = string.gsub, string.find, string.sub

local Util = ns.Util
local LEAD = "[^\128-\191]"

function Util.Utf8Len(s)
	local _, n = gsub(s, LEAD, "")
	return n
end

local function offset(s, n)
	local pos = 1
	for _ = 2, n do
		pos = find(s, LEAD, pos + 1) or #s + 1
	end
	return pos
end

function Util.Utf8Sub(s, i, j)
	return sub(s, offset(s, i), j and offset(s, j + 1) - 1 or #s)
end
