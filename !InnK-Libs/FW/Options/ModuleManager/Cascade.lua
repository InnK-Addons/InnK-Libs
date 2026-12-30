local _, ns = ...
if ns.legacy then return end

local Options = ns.Options

local function walk(m, seen, out)
	local list = m._k.hardDependents
	if not list then return end
	for i = 1, #list do
		local d = list[i]
		if not seen[d] then
			seen[d] = true
			local man = d._k.man
			if d._k.status == "ENABLED" and not man.service and not man.context then out[#out + 1] = d.title or d.id end
			walk(d, seen, out)
		end
	end
end

function Options.Cascade(m)
	local out = {}
	walk(m, { [m] = true }, out)
	return out
end
