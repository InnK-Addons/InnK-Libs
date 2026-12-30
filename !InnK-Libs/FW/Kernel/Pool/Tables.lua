local _, ns = ...
if ns.legacy then return end

local wipe = wipe

local MAX = 256
local free, n = {}, 0

local Pool = {}
ns.Pool = Pool

function Pool.Table()
	if n == 0 then return {} end
	local t = free[n]
	free[n] = nil
	n = n - 1
	return t
end

function Pool.Release(t)
	wipe(t)
	if n < MAX then
		n = n + 1
		free[n] = t
	end
end
