<p align="center">
  <img src="https://raw.githubusercontent.com/InnK-Addons/.github/main/banners/InnK-Libs.webp" alt="InnK Libs" width="100%">
</p>

<p align="center">
  <a href="https://github.com/InnK-Addons/InnK-Libs/releases/download/reborn-latest/InnK-Libs-reborn-latest.zip"><img src="https://img.shields.io/badge/Reborn-скачать_ZIP-ffb31a?style=for-the-badge&labelColor=0a0d1c" alt="Скачать InnK Libs для Sirus Reborn"></a>
  <a href="https://github.com/InnK-Addons/InnK-Libs/releases/latest/download/InnK-Libs-latest.zip"><img src="https://img.shields.io/badge/3.3.5a-скачать_ZIP-ffb31a?style=for-the-badge&labelColor=0a0d1c" alt="Скачать InnK Libs для Sirus 3.3.5a"></a>
  <a href="https://discord.gg/innk"><img src="https://img.shields.io/badge/Discord-InnK_Addons-b46bff?style=for-the-badge&logo=discord&logoColor=white&labelColor=0a0d1c" alt="Discord"></a>
</p>

# InnK Libs для Sirus Reborn

Пакет общих библиотек нужен для работы ElvUI и других аддонов. Для нескольких аддонов достаточно установить один пакет на каждый клиент.

## Установка и обновление

1. Закройте игру. Скачайте архив для своего клиента по одной из кнопок выше.
2. Распакуйте папку `!InnK-Libs` в `Interface\AddOns`. Сохраните восклицательный знак в названии папки.
3. Запустите игру и убедитесь, что `!InnK-Libs` включён в списке модификаций на экране выбора персонажа.

Если вы играете на обоих клиентах, скачайте отдельный архив для каждого.

В Reborn команда `/innkfw` открывает список аддонов, настройки модулей и диагностику.

## Полосы таймеров для разработчиков

Укажите `!InnK-Libs` в `Dependencies` своего аддона. Полосы с обратным отсчётом доступны через `InnKFW.UI.TimerBars`. Они используют общий пул и не меняют поведение стандартного элемента `bar` в FW.

```lua
local bars = InnKFW.UI.TimerBars
local bar = bars:New("Interface\\TargetingFrame\\UI-StatusBar", 180, 18)
bar:SetPoint("CENTER")
bar:SetLabel("До начала боя")
bar:SetDuration(10)
bar:Start()
```

Вызовы `bar:Pause()` и `bar:Resume()` приостанавливают и возобновляют отсчёт. При истечении времени или вызове `bar:Stop()` полоса возвращается в пул. Если аддон хранит ссылку на полосу, удалите её в обработчике `bars.RegisterCallback(owner, "LibCandyBar_Stop", onStop)`. Обработчик принимает имя события и полосу. Для отписки используйте `bars.UnregisterCallback(owner, "LibCandyBar_Stop")`.

[История изменений](CHANGELOG.md) · [Помощь и сообщения об ошибках в Discord](https://discord.gg/innk)

Библиотеки принадлежат своим авторам. Условия их использования указаны в файлах лицензий и исходном коде библиотек.
