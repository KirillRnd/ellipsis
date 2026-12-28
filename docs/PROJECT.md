# Эллипс · навигация по проекту

Начните с [правил проекта](../AGENTS.md), поручения и [текущего состояния](CURRENT.md). При независимом первом впечатлении от выданного кадра сначала ответьте по нему без доступа к решению. Остальные материалы открывайте по задаче. Если изменили договорённость или игровую границу, обновите соответствующий источник и короткую сводку. Историю экспериментов храните отдельно.

<a id="project-skills"></a>
## Два проектных навыка

| Поручение | Вход | Материалы по задаче |
|---|---|---|
| Спроектировать, сделать или изменить | [ellipse-scene-production](../tools/skills/ellipse-scene-production/SKILL.md) | [Место](SCENE_PRODUCTION.md#place) · [Рисунок](SCENE_PRODUCTION.md#art) · [Adventure](SCENE_PRODUCTION.md#adventure) · [Речь](SCENE_PRODUCTION.md#speech) · [Движок](SCENE_PRODUCTION.md#engine) · [Arena](SCENE_PRODUCTION.md#arena) · [Музыка](SCENE_PRODUCTION.md#sound) |
| Оценить промежуточный результат, проверить игру, вернуться к замечанию | [ellipse-scene-acceptance](../tools/skills/ellipse-scene-acceptance/SKILL.md) | [Масштаб и метод проверки](ART_CHECK.md) · [П01–П13](ellipse_v8_detailed_plan_v2.md#player-checks) · [Открытые замечания](CURRENT.md#playtest) |

После сжатия контекста начните с исходного вопроса игрока и последнего проверенного состояния. Откройте нужную часть инструкции в текущей рабочей копии. Если один исполнитель делает и проверяет, оба этапа остаются в одном поручении.

### Когда подключать универсальные навыки

Выбирайте по задаче. Правила Эллипса действуют и тогда, когда работа началась с универсального навыка.

| Технический шаг | Привязка к проекту |
|---|---|
| `blender-expert`, `imagegen` | Сначала [география и камера](SCENE_PRODUCTION.md#place), при необходимости макет и несколько видов. После генерации сравнить с соседями и собрать из игровых слоёв. |
| `visual-preview`, `video-understanding` | Для геометрии сопоставить виды рядом, для текста смотреть окно в исходном масштабе, для движения выбрать нужный отрезок. Проверить наличие аудио до выводов о звуке. |
| `local-browser-check`, `report-verification` | Установить версию HTML и внешних ресурсов, проверить в браузере через loopback. После переноса отдельно увидеть кадр Godot. |
| `dialogue` | Сверить характер, прямую игровую функцию реплики и знания говорящего при данном порядке событий. Сохранить ясный ответ на действие. |
| `audio-design`, `godot-audio` | Сначала определить, чья тема должна звучать и где смениться. Затем настроить проигрывание и прослушать переход. |
| `godot-gdscript-patterns` | Найти аналог в общем коде и сверить границы Adventure и Arena до создания компонента. |
| `godot-gdscript-headless-testing` | Проверить состояния и ошибки. Затем сопоставить с [реальной попыткой игрока](ART_CHECK.md#follow-up). |
| `godot-export` | При поручении на сборку выполнить [проверки целевой версии](ellipse_v8_detailed_plan_v2.md#chapter-delivery), отдельно зафиксировать проверенный участок в EXE. |

**Восстановление на другой машине.** Версионные исходники находятся в `tools/skills/` и читаются прямо из проекта, даже если локальных навыков нет. Каталоги с теми же двумя именами в `$CODEX_HOME/skills` (обычно `~/.codex/skills`) служат для обнаружения. При обновлении навыков сверяйте и описание в начале файла, и инструкции. После проверки различий синхронизируйте только эти два `SKILL.md` из проекта при поручении на их установку или изменение. Для обычной работы над игрой ничего устанавливать не требуется.

Следующая проверка в PowerShell сравнивает тексты с учётом разницы окончаний строк и ничего не записывает.

```powershell
$codexRoot = if ($env:CODEX_HOME) { $env:CODEX_HOME } else { Join-Path $HOME '.codex' }
foreach ($name in 'ellipse-scene-production', 'ellipse-scene-acceptance') {
    $local = Join-Path $codexRoot "skills/$name/SKILL.md"
    if (-not (Test-Path -LiteralPath $local -PathType Leaf)) { "$name отсутствует"; continue }
    $source = Get-Content -LiteralPath "tools/skills/$name/SKILL.md" -Raw -Encoding utf8
    $installed = Get-Content -LiteralPath $local -Raw -Encoding utf8
    [pscustomobject]@{ Skill = $name; Same = ($source.Replace("`r`n","`n") -ceq $installed.Replace("`r`n","`n")) }
}
```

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

Команда `qa` по умолчанию выводит план. Для выполнения выбранной команды добавьте **`--run`**. Windows, PowerShell и импортированный проект Godot. Выберите один способ подбора из `--scene`, `--scope`, `--changed`, `--test`. Можно повторять `--scope`. Для последовательности или возврата добавьте `--route` к подбору по области, сцене или изменениям. С явным `--test` этот ключ несовместим. Общие тесты выполняются один раз. Подбор по изменённым файлам эвристический. Если файл игры не распознан, уточните область вручную. Проверки моделей Python и художественная оценка остаются отдельными.

[Запускатель](../tools/run_v8_checks.ps1) выполняет именованные тесты последовательно в отдельных профилях. Первая ошибка останавливает набор. Итог, журналы и параметры запуска находятся в `build/v8_checks/<запуск>/`. Лимит задаёт `--timeout` в секундах на тест. Перед повтором уточните причину сбоя. Не запускайте несколько сеансов Godot одновременно.

Для проверки кадра и ввода используйте команду входа из `scene`, затем управляйте своим сеансом через `scene.ps1`. При оценке первого знакомства начните до появления подсказки. Успех прямого входа не доказывает, что игрок нашёл нужный объект.

## Визуальная проверка

[Выбор эталона и проверка восприятия](ART_CHECK.md) · [сценарии, кадры, локальная статистика](QA_PLAY.md).

```powershell
python tools/ellipse.py refs transitions
python tools/ellipse.py play tools/qa/scenarios/desk.json --capture selected
```

`play` сразу открывает свой сеанс Godot и завершает его после сценария. `refs` читает только локальный каталог. Самопроверка инструментов без запуска игры — `python -B -m unittest discover -s tools/qa`.
