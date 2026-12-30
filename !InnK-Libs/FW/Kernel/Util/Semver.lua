local _, ns = ...
if ns.legacy then return end

local strmatch, strlower, tostring, tonumber = string.match, string.lower, tostring, tonumber

local function parts(v)
	local a, b, c, rest = strmatch(tostring(v), "^v?(%d+)%.?(%d*)%.?(%d*)(.*)")
	local label, n = strmatch(rest or "", "^%-(%a+)%.?(%d*)")
	return tonumber(a) or 0, tonumber(b) or 0, tonumber(c) or 0, label and strlower(label), tonumber(n) or 0
end

function ns.Util.SemverCompare(x, y)
	local a1, a2, a3, ap, an = parts(x)
	local b1, b2, b3, bp, bn = parts(y)
	if a1 ~= b1 then return a1 < b1 and -1 or 1 end
	if a2 ~= b2 then return a2 < b2 and -1 or 1 end
	if a3 ~= b3 then return a3 < b3 and -1 or 1 end
	if ap == bp then return an == bn and 0 or an < bn and -1 or 1 end
	if not ap then return 1 end
	if not bp then return -1 end
	return ap < bp and -1 or 1
end
