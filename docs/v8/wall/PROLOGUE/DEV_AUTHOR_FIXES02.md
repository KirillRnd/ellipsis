# DEV_AUTHOR_FIXES02

11 октября 2026. COMPLETE: ровно две новые авторские правки. Жёлтый preview получил круг начала и стрелочный конец; настоящие попадания по Adventure/аренной учебной мишени дают читаемую красную вспышку с прежними shake0.24s/fade0.35s. Причина прежней невидимости: defeated заменял hit tint; умножение исходного RGB плохо читалось. Теперь смешивание RGB сохраняет альфу и работает одновременно с fade.

Runtime-коммит `be9bf81761f6cd63761bdafd310adc9b786105f1`: DirectionAimPreview.gd, AdventureItem.gd, CombatTargetFeedback.gd, PrologueTrainingTarget.gd. Чужой dirty checkout сохранён. Галочки1.3 не возвращались, волны/физика/урон/зачёт не менялись.

[REPORT и JPEG](../../../../review/v8/015_prologue/AUTHOR_FIXES02/REPORT.md): настоящий Голубой contact→cyan_solved в1.3, ясные endpoints вправо/вверх на фоне3.2, отсутствие preview при выборе/маленьком drag, меню cancel count2 и release count3; арена1.4 HP8→7 с красным flash, следующий hit HP7→6 с измеренной вибрацией рисунка и неизменным position. Одна собственная сессия authorfix02 PID9708, stop forced=false/exit0/без ERROR. Пользовательский Godot Project Manager PID48496 сохранён; временная адресная копия launch guard удалена, tools не изменены.

Сдача COMPLETE только по этим двум правкам; полного прохода/авторской приёмки нет. Остатка/блокеров нет. G01/G02 и остальная очередь не возобновлялись, новых чатов/субагентов/отдельного QA нет.

Актуальное уточнение автора: df1f7fd возвращает прежний мягкий tint(1,0.55,0.45), удаляет интенсивный shader/дополнительный Sprite2D. Hit0.24s имеет приоритет над серым defeated, альфа fade0.35s/вибрация сохранены. Реальный volley→cyan_solved в1.3, новый JPEG10_cyan_soft_hit в REPORT. authorfix02_soft PID47968 stop forced=false/exit0; при завершении один resource-in-use ERROR, без SCRIPT ERROR. Пользовательский Project Manager36476 сохранён. Жёлтая стрелка не менялась.
