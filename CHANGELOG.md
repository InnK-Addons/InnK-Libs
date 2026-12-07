# Изменения

## 1.0.0

- Первая версия. Библиотеки, которые сами ничего не делают, пока их не вызовет аддон: LibStub, CallbackHandler, одиннадцать библиотек Ace3, LibSharedMedia, LibDataBroker, LibDBIcon, LibDeflate, LibSerialize, LibCompress, LibTranslit, LibAnim и UTF8.
- LibDeflate: один способ кодирования данных для обмена между игроками. Раньше он зависел от набора аддонов, и игроки с разными наборами могли не получать данные друг друга.
- AceBucket: событие с аргументом `false` больше не теряется.
