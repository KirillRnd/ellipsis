# DEV_AUTHOR_FIXES01

11 октября 2026. Единственный developer, codex/v8. R00–R10 по PROLOGUE_DEVELOPER_RESTART02 выполнены с принятым тканевым fresh_r2 вместо отклонённого fresh_r1. Dirty дерево/история сохранены; чужие процессы не завершались.

- [x] R00/UI08: оформлены существующие DEV28 diff/PASS/семь exit0. Реализация принадлежит прежнему developer; повторная игра не запускалась.
- [x] R01 обычный курсор v7
- [x] R02 ориентация Ковырялки
- [x] R03 имя Астарима
- [x] R04 отклик Adventure-мишени
- [x] R05 пульсация спрайтов ×0.8
- [x] R06 линия Жёлтого при удержании
- [x] R07 анонс Фиолетового диска
- [x] R08 ART03_PASSAGE — принятый автором frozen fresh_r2 интегрирован
- [x] R09 портреты по пояс
- [x] R10 STORY09 r3

[REPORT](../../../../review/v8/015_prologue/AUTHOR_FIXES01/REPORT.md). R00: dd616d1. Старые сцены/арены сохранены. G01/G02 вне очереди, не выполнены.

R01–R07/R09:79e1d42. R10:8059372. STORY09r3: docs/v8/narrative/PROLOGUE_STORY09/r3/{TEXT.md,DRAMATURGY.md,handoff.json}, runtime content/prologue_polish/dramaturgy.json без литературной правки;26/83 и реальные pry/reaction/restore подтверждены. Проверки миграции и ordinary-menu resume PASS; см.REPORT.

Исторический R08: интегрирована ART03_PASSAGE_FRESH_R1_20261011_FINAL, затем автор прямо отклонил шлюзовый образ (userMessage01a12c88-88ed-7d52-8161-067449d54c29). fresh_r1 сохранён в истории, runtime теперь заменён на принятый тканевый fresh_r2. Арены не менялись.

Исторический r1 и исправления выхода:2cb76be. Принятый актуальный R08/r2:8ad1ec9. Документальные checkpoints:38f63bb,d30cb88,d87f790. Все продуктовые пакеты локально закреплены.

Исторические проверки r1: prologue_passage_smoke PASS225300_543; RU/EN бой→OPEN→W→2.1, JPEG в REPORT, final exit0/без ERROR. story09_resume PASS225337_006 и announcement_resume PASS225303_826. Все собственные сессии штатно остановлены. Полный новый проход/авторская приёмка не заявлены.

Текущий R08: ART03_PASSAGE_FRESH_R2_FABRIC_20261011_FINAL, READY/frozen/ACCEPTED из production/v8/art/PROLOGUE_ART03_PASSAGE/fresh_r2/{HANDOFF.md,manifest.json,closed.png,open.png}; источник ART03_PASSAGE_FRESH.md. Автор принял спрайты, точный размер/положение передал разработчику. Runtime-копии точны,1161×612RGBA, собственный рисованный свет без shader/Light2D. Выбраны scale0.2,world anchor640/60,source anchor580.5/306: коридор400→80px, контакт640/103.6 внутри прежнего trigger. Физика/арены/Old Sluice прежние; геометрия r1 не наследована.

PASS prologue_passage_smoke230739_865: все1.4/2.3/3.3, canvas/scale/alignment/порог, оба состояния/физика/trigger/Old Sluice. art03_fabric_r2: обычные right-click/resonator_volley→OPEN→move_up→2.1, health30, без назначения успеха/урона. JPEG CLOSED/OPEN1.4 и CLOSED2.3/3.3 просмотрены, фото не обрезаны; FABRIC_R2_SOURCE_CHECK.json подтверждает hashes/альфу/runtime. Сессия exit0/forced=false/без ERROR. Пределы и первоначальное неверное имя input-action записаны в REPORT; полный проход не заявлен.

Остатка/зависимостей нет. Остальные правки не повторялись; новых чатов/QA-циклов/субагентов нет. Только локальная фиксация, без push. Прежняя остановка R08 снята фактической готовностью и интеграцией принятой r2.

Последующая прямая правка автора выполнена: ткань увеличена ×1.75(scale0.35), верхние крепления верёвок source(580.5,60) на крае арены world(640,84), коридор140px/порог246.4. Боковые коллизии соответствуют размеру палатки; закрытый полог блокирует вход, открытый освобождает. Trigger Rect2(570,220.4,140,26). Предыдущие значения0.2/неизменных коллизий выше исторические. Frozen PNG/арены/Old Sluice сохранены.

PASS prologue_passage_smoke231422_198 во всех трёх комнатах. Реальная fabric_large_175: move_up закрыт→y271.67; обычный бой→OPEN; move_up→2.1, затем exit0/forced=false/без ERROR. CLOSED/OPEN JPEG и действия в REPORT.

Финальный расширенный prologue_passage_smoke PASS231629_798: физика/рисунок прохода выключены вне трёх gate-арен, включая босса и документы; невидимых препятствий нет.

Локальный коммит увеличения/привязки/коллизий:63ffa4d.

Уточнение по Paint автора: отмечены боковые колышки source(155,280)/(1009,280). Текущая привязка source(580.5,280)→world(640,84), палатка сдвинута вверх77px при том же ×1.75. Обе красные точки world y84; порог169.4/глубина коллизий85.4/trigger(570,143.4,140,26). Старые координаты выше исторические. PASS prologue_passage_smoke232029_278 и реальный бой→OPEN→2.1/exit0 без ERROR. Новые JPEG/факты в REPORT.

Локальный коммит уточнения по красным точкам: c12c41b.
