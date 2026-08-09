# ellipsis

## Запуск Godot в Codex / sandbox

На Windows запускайте локальный Godot через `tools\godot.cmd`, а не напрямую через `.exe`.
Sandbox не разрешает Godot записывать профиль, логи и `user://` в `%APPDATA%`; в Godot 4.7 это
может приводить к нативному падению с `signal 11`. Launcher временно перенаправляет эти пути в
игнорируемый локальный каталог `Godot_v4.7-stable_win64.exe\editor_data` и не изменяет системные
переменные среды пользователя.

Из корня репозитория:

```powershell
# Открыть редактор
.\tools\godot.cmd --editor --path .\godot

# Проверить импорт проекта и GDScript без запуска игры
.\tools\godot.cmd --headless --editor --quit --path .\godot

# Запустить Dev Room в headless-режиме на 1200 кадров
.\tools\godot.cmd --headless --path .\godot res://scenes/DeveloperRoom.tscn --quit-after 1200

# Запустить главный проект
.\tools\godot.cmd --path .\godot
```

`--quit-after` принимает количество кадров, а не секунд. В sandbox Godot может вывести
`Failed to read the root certificate store`; это ограничение доступа к системному хранилищу
сертификатов, оно не мешает локальной загрузке проекта и smoke-тестам.

## Архитектура Резонансов 6.2

Экспериментальный runtime Dev Room разделён на три односторонних слоя:

1. `scripts/resonance/ResonanceRuntime.gd`, `DeveloperWaveGeometry.gd`,
   `ResonanceGraphGeometry.gd`, `ResonancePersistentGeometry.gd` и
   `DeveloperResonanceGeometry.gd` рассчитывают время, фронты, пересечения,
   состояние геометрии и запечатанную render-модель.
2. `scripts/dev/DeveloperResonanceRenderer.gd` только воспроизводит нейтральные команды
   `line`, `polyline`, `circle` и `arc`. Renderer не получает волны, группы Резонансов,
   simulation time или gameplay state.
3. `scripts/dev/DeveloperResonanceEffects.gd` получает копии семантических runtime-событий
   и выпускает независимые gameplay/VFX-команды. Effect-слой не может изменять геометрию.

Проверка архитектурных границ и всех 13 Dev Room-пресетов:

```powershell
.\tools\godot.cmd --headless --path .\godot --script res://tests/developer_room_smoke.gd
python tools\verify_v6_static.py
```

### Режимы Dev Room

Dev Room открывается в режиме `Gameplay`: три Резонатора, FIFO-замена старейшего,
snap 16 px, игровой `AbilityHud`, одиночный/непрерывный залп ПКМ и обе формы Ковырялки.
Ковырялка отображается серым корпусом Резонатора, но не входит в цветовую цепочку или FIFO.
Короткий ЛКМ оставляет неориентированный корпус на `0,72 с` и один фронт; удержание ЛКМ —
ориентированный корпус на `2,70 с` и до трёх фронтов. Новая установка заменяет предыдущую.
Для Жёлтого и Золотого мышь заранее показывает радиальное направление фронта, и короткое
нажатие `E` ставит Резонатор с этим направлением. Удержание `E` фиксирует позицию и позволяет
переопределить направление жестом; в центре арены короткое нажатие повторяет последнее.

Кнопка режима переключает Dev Room в `Laboratory`. В нём сохраняются лимит пять,
непрерывный каскад и принятые пресеты всех 13 Резонансов. Переключение режима очищает
источники, волны и persistent geometry, чтобы состояния двух сценариев не смешивались.
