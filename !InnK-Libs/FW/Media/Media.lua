local _, ns = ...
if ns.legacy then return end

local PATH = "Interface\\AddOns\\" .. ns.path .. "Media\\"

local Media = {
	path = PATH,
	white = "Interface\\Buttons\\WHITE8X8",
	corners = PATH .. "Textures\\corners.tga",
	shadow = PATH .. "Textures\\shadow.tga",
	icons = PATH .. "Textures\\icons.tga",
	font = STANDARD_TEXT_FONT,
}
ns.Media = Media

local LSM = LibStub("LibSharedMedia-3.0", true)
if LSM then
	LSM:Register("statusbar", "InnKFW Flat", Media.white)
	LSM:Register("background", "InnKFW Flat", Media.white)
end
