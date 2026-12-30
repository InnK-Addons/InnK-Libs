local _, ns = ...
if ns.legacy then return end
if GetLocale() ~= "ruRU" then return end

local L = ns.L

L["System window"] = "Системное окно"
L["Addons"] = "Аддоны"
L["Modules"] = "Модули"
L["Diagnostics"] = "Диагностика"
L["none"] = "нет"
L["service"] = "сервис"
L["requires: %s"] = "требует: %s"
L["optional: %s"] = "по желанию: %s"
L["needed by: %s"] = "нужен для: %s"
L["These modules depend on it and will turn off too:\n%s"] = "От него зависят и тоже выключатся:\n%s"
L["Cancel"] = "Отмена"
L["Turn off"] = "Выключить"
L["modules on: %d of %d"] = "модулей включено: %d из %d"
L["no addons on the core yet"] = "на ядре пока нет аддонов"
L["Network to chat"] = "Сеть в чат"
L["Move blocks"] = "Двигать блоки"
L["Minimap button"] = "Кнопка у миникарты"
L["the log is empty"] = "лог пуст"
L["core %s, API %s"] = "ядро %s, API %s"
L["newer seen: %s"] = "видели новее: %s"
L["Profiler: on"] = "Профайлер: включён"
L["Profiler: off"] = "Профайлер: выключен"
