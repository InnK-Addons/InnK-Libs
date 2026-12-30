local _, ns = ...
if ns.legacy then return end
local L = ns.L

L["System window"] = true
L["Addons"] = true
L["Modules"] = true
L["Diagnostics"] = true
L["none"] = true
L["service"] = true
L["requires: %s"] = true
L["optional: %s"] = true
L["needed by: %s"] = true
L["These modules depend on it and will turn off too:\n%s"] = true
L["Cancel"] = true
L["Turn off"] = true
L["modules on: %d of %d"] = true
L["no addons on the core yet"] = true
L["Network to chat"] = true
L["Move blocks"] = true
L["Minimap button"] = true
L["the log is empty"] = true
L["core %s, API %s"] = true
L["newer seen: %s"] = true
L["Profiler: on"] = true
L["Profiler: off"] = true
