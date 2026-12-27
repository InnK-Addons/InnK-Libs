<p align="center">
  <img src="https://raw.githubusercontent.com/InnK-Addons/.github/main/banners/InnK-Libs.webp" alt="InnK Libs" width="100%">
</p>

<p align="center">
  <a href="https://github.com/InnK-Addons/InnK-Libs/releases"><img src="https://img.shields.io/badge/3.3.5-ZIP-ffb31a?style=for-the-badge&labelColor=0a0d1c" alt="Выпуски для 3.3.5"></a>
  <a href="https://discord.gg/innk"><img src="https://img.shields.io/badge/Discord-InnK_Addons-b46bff?style=for-the-badge&logo=discord&logoColor=white&labelColor=0a0d1c" alt="Discord"></a>
</p>

<p align="center"><b>Общие библиотеки для Sirus 3.3.5a</b></p>

### Установка

На [странице выпусков](https://github.com/InnK-Addons/InnK-Libs/releases) выберите самый свежий выпуск для своего клиента. У каждого клиента своя нумерация версий. Пока идёт тестирование Reborn, выбирайте для него выпуск с пометкой **Pre-release** и тегом `reborn-v…`. Метка **Latest** пока указывает на 3.3.5a.

| Клиент | Пример тега | Архив в разделе Assets |
| --- | --- | --- |
| [Sirus 3.3.5a](https://github.com/InnK-Addons/InnK-Libs/tree/main) | `v1.4.1` | `InnK-Libs-latest.zip` |
| [Sirus Reborn](https://github.com/InnK-Addons/InnK-Libs/tree/reborn) | `reborn-v0.2.0` | `InnK-Libs-reborn-latest.zip` |

Закройте игру. Извлеките папку `!InnK-Libs` в `Interface\AddOns` выбранного клиента. Сохраните восклицательный знак в имени папки, чтобы библиотеки загрузились первыми. Если установлены оба клиента, каждому нужна своя папка `!InnK-Libs`.

### Возможности

- Одна копия библиотек на все аддоны вместо отдельной копии в каждом.
- Загружается первой и отдаёт свои версии библиотек остальным аддонам. Исправление библиотеки приходит одним обновлением сразу во все аддоны.
- У всех игроков работает один и тот же код библиотек, какой бы набор аддонов ни стоял.
- Аддонам без встроенных копий общих библиотек нужен включённый `!InnK-Libs`. Остальные могут работать и без пакета.

### Чат

- Пак показывает персональные иконки рядом с именами некоторых персонажей. Иконку видят игроки с включённым паком. При выборе иконки учитывается игровой мир. Поддерживаются стандартный чат Sirus, ElvUI, WIM и подписи входящих сообщений в WhisperMessenger с поддержкой InnK.

### Состав

- LibStub, CallbackHandler-1.0
- Ace3: AceAddon, AceEvent, AceTimer, AceBucket, AceHook, AceDB, AceDBOptions, AceConsole, AceComm с ChatThrottleLib, AceSerializer, AceLocale
- Окна настроек: AceGUI-3.0 со стандартными виджетами, AceGUISharedMediaWidgets-1.0, AceConfig-3.0, AceConfigCmd-3.0, AceConfigRegistry-3.0, AceConfigDialog-3.0
- LibSharedMedia-3.0, LibDataBroker-1.1, LibDBIcon-1.0
- LibDeflate, LibSerialize, LibCompress
- LibTranslit-1.0, LibAnim, UTF8
- LibGroupTalents-1.0, LibTalentQuery-1.0, LibHealComm-4.0
- LibRangeCheck-2.0, SpellRange-1.0, LibCustomGlow-1.0
- LibBabble-3.0 и переводы названий: LibBabble-Boss-3.0, LibBabble-Class-3.0, LibBabble-Faction-3.0, LibBabble-Inventory-3.0, LibBabble-Zone-3.0
- Дополнения Ace3: AceTab-3.0, AceGUI-3.0-SpellLoader, LibDualSpec-1.0, LibSink-2.0
- Ace2: AceLibrary, Deformat-2.0, Crayon-2.0 вместе с LibCrayon-3.0
- Окна и меню: LibWindow-1.1, LibUIDropDownMenu и LibEasyMenu (1.07.7030024931), LibSimpleOptions-1.01, LibAboutPanel, tekKonfig-AboutPanel, tekKonfig-Scroll
- DongleStub, Dongle-1.2, AstrolabeMapMonitor
- LibRevision, Babylonian, SelectBox, PanelScroller, ScrollSheet
- LibItemSearch-1.0, CustomSearch-1.0, Unfit-1.0, LibDeformat-3.0
- LibBossIDs-1.0, DRData-1.0, LibPeriodicTable-3.1, LibTradeLinks-1.0, LibGraph-2.0
- LibGetFrame-1.1, LibChatHandler-1.0, LibAdiEvent-1.0, LibDebug-1.0, LibJSON-1.0, LibRPC-1.0, Classy-1.0

В папке `Libs` лежат и библиотеки, которые пак не загружает. Одни сразу после загрузки перехватывают функции или меняют окна игры, обходят карту, отвечают другим игрокам или добавляют команды чата. Другие самим наличием меняют работу аддонов, сделаны под один аддон или требуют незагружаемую библиотеку. Аддоны, которым они нужны, загружают свои копии.

Библиотеки принадлежат своим авторам и распространяются на условиях своих проектов. Если автор положил файл лицензии или указал её в начале кода, она лежит в папке библиотеки. Пак меняет номера версий библиотек и исправляет в них ошибки, исправления перечислены в [CHANGELOG](CHANGELOG.md).

### Авторам аддонов

Если аддон загружает общие библиотеки только из пакета, укажите в файле `.toc` строку `## Dependencies: !InnK-Libs`. Если у аддона уже есть обязательные зависимости, добавьте `!InnK-Libs` к их списку. Проверьте, что пакет загружает все нужные библиотеки.

Если аддон может работать на встроенных копиях, укажите `## OptionalDeps: !InnK-Libs`. Тогда игра загрузит пакет первым, если он установлен и включён.

Для включения аддона в приветствие добавьте в основной файл `.toc` две строки и укажите короткое название без цветовой разметки.

```toc
## X-InnK: 1
## X-InnK-Name: Example
```

Вспомогательные модули оставьте без меток. Если короткое название не задано, используется имя папки аддона.

Для собственных окон чата можно получить `LibStub:GetLibrary("LibInnKChat-1.0", true)`. Если библиотека загружена, `GetIcon(sender, height)` возвращает строку текстуры или пустой результат. Передавайте имя персонажа с миром, если он известен. Высоту можно не указывать. Добавляйте текстуру только к видимой подписи, сохраняя исходное имя и ссылку на игрока.

### Ошибки и предложения

Пишите в [Discord](https://discord.gg/innk).

Полная история изменений: [CHANGELOG](CHANGELOG.md).
