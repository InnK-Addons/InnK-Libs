local _, ns = ...
if ns.legacy then return end

local format = string.format

local Util = ns.Util

function Util.Hex(r, g, b)
	return format("%02x%02x%02x", r * 255 + 0.5, g * 255 + 0.5, b * 255 + 0.5)
end

function Util.Paint(text, hex)
	return "|cff" .. hex .. text .. "|r"
end
