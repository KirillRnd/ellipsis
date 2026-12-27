# Эллипс · навигация по проекту

Начните с [правил проекта](../AGENTS.md), поручения и [текущего состояния](CURRENT.md). Остальные материалы открывайте по задаче. Если изменили договорённость или игровую границу, обновите соответствующий источник и короткую сводку. Историю экспериментов храните отдельно.

## Где искать

| Вопрос | Источник |
| --- | --- |
| Что задумано | [Канон](ellipse_lore_bible_v1_0.md) · [Три Пути](ellipse_chapter1_three_paths_v3.md) · [План](ellipse_v8_detailed_plan_v2.md) |
| По каким условиям игрок проходит дальше | [Пролог](prologue_geography.html) · r26 [география](chapter_one_geography_r26.html), [квесты](chapter_one_quests_r26.html), [подземелья](chapter_one_dungeons_r26.html) |
| Что работает сейчас | [Участок в Godot и маршруты проверки](chapter_one_godot.md) · [запуск](../README.md) |
| Ввод, предметы, переходы | [AdventureStage](../godot/scripts/adventure/AdventureStage.gd) · [пролог](../godot/scripts/adventure/PrologueVoyage.gd) · [Фиолетовый](../godot/scripts/chapter/r26/Violet.gd) |
| Как звучит персонаж, как показать графику | [Реплики Фиолетового](chapter_one_violet_texts.html) · [форматы](v8/protocols/IMAGE_FORMATS.md) |

## Быстрый поиск

Из корня, Python 3.11, стандартная библиотека. Для `changes` потребуется Git. Все команды ниже читают файлы с диска, включая текущие изменения. Выбирайте одну по вопросу.

```powershell
python tools/ellipse.py scene voyage:boom
python tools/ellipse.py scene r26:d01/gap
python tools/ellipse.py class AdventureStage --limit 12
python tools/ellipse.py function AdventureStage._field_click
python tools/ellipse.py callers AdventureStage.tell --limit 6
python tools/ellipse.py related VoyageCrane
python tools/ellipse.py changes godot/scripts/adventure
```

- `scene` показывает условия, выходы, объекты, ссылки на код и вход через [scene.ps1](../tools/qa/scene.ps1), если он предусмотрен. Список включает взаимоисключающие состояния. Упоминание ID в тесте само по себе не доказывает покрытие.
- Для класса подходит имя файла, `class_name` или путь `res://…gd`. Знак `?` отмечает возможную связь. При динамическом вызове сверяйте получателя в коде. Большие ответы листайте через `--offset` и `--limit`.
- `changes` сравнивает HEAD с диском, включая новые файлы. Имена функций из фрагментов Git приблизительны. В общей рабочей копии ограничивайте запрос своими путями.

## Как выбрать проверку

| Что меняется | С чего начать | Когда расширять |
| --- | --- | --- |
| Вариант композиции в HTML | Сравнить в браузере через loopback в игровом масштабе | После согласования и переноса проверить кадр в игре |
| Один предмет или выход | Прямой вход, JPEG до и после, попадание и промах | При смене состояния проверить возврат |
| Общий ввод, курсор или интерфейс | Пролог и глава, обычный случай и исключение | При влиянии на последовательность действий добавить маршрут |
| Условия квеста, сохранение, награда | Проверить обе стороны условия, повторный вход и загрузку | Пройти затронутую линию с естественного старта, при развилке проверить смену Пути до выбора |

```powershell
python tools/ellipse.py qa --help
python tools/ellipse.py qa --scene r26:port
python tools/ellipse.py qa --changed godot/scripts/PhaseCursor.gd
python tools/ellipse.py qa --scope cursor --scope adventure
python tools/ellipse.py qa --scope crane --route
python tools/ellipse.py qa --test adventure_item_cursor
```

Команда `qa` по умолчанию выводит план. Для выполнения выбранной команды добавьте **`--run`**. Windows, PowerShell и импортированный проект Godot. `--route` расширяет набор для области. Общие тесты выполняются один раз. Подбор по изменённым файлам эвристический. Если файл игры не распознан, уточните область вручную. Проверки моделей Python и художественная оценка остаются отдельными.

[Запускатель](../tools/run_v8_checks.ps1) выполняет именованные тесты последовательно в отдельных профилях. Первая ошибка останавливает набор. Итог, журналы и параметры запуска находятся в `build/v8_checks/<запуск>/`. Лимит задаёт `--timeout` в секундах на тест. Перед повтором уточните причину сбоя. Не запускайте несколько сеансов Godot одновременно.

Для проверки кадра и ввода используйте команду входа из `scene`, затем управляйте своим сеансом через `scene.ps1`. При оценке первого знакомства начните до появления подсказки. Успех прямого входа не доказывает, что игрок нашёл нужный объект.

## Визуальная проверка

[Выбор эталона и проверка восприятия](ART_CHECK.md) · [сценарии, кадры, локальная статистика](QA_PLAY.md).

```powershell
python tools/ellipse.py refs transitions
python tools/ellipse.py play tools/qa/scenarios/desk.json --capture selected
```

`play` сразу открывает свой сеанс Godot и завершает его после сценария. `refs` читает только локальный каталог. Самопроверка инструментов без запуска игры — `python -B -m unittest discover -s tools/qa`.
