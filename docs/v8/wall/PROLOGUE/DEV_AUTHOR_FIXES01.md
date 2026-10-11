# DEV_AUTHOR_FIXES01

11 октября 2026. Единственный developer, codex/v8. R00–R10 по PROLOGUE_DEVELOPER_RESTART02 выполнены. Dirty дерево сохранено; чужие процессы не завершались.

- [x] R00/UI08: оформлены существующие DEV28 diff/PASS/семь exit0. Реализация принадлежит прежнему developer; повторная игра не запускалась.
- [x] R01 обычный курсор v7
- [x] R02 ориентация Ковырялки
- [x] R03 имя Астарима
- [x] R04 отклик Adventure-мишени
- [x] R05 пульсация спрайтов ×0.8
- [x] R06 линия Жёлтого при удержании
- [x] R07 анонс Фиолетового диска
- [x] R08 ART03_PASSAGE
- [x] R09 портреты по пояс
- [x] R10 STORY09 r3

[REPORT](../../../../review/v8/015_prologue/AUTHOR_FIXES01/REPORT.md). R00: dd616d1. Старые сцены/арены сохранены. G01/G02 вне очереди, не выполнены.

R01–R07/R09:79e1d42. R10:8059372. STORY09r3: docs/v8/narrative/PROLOGUE_STORY09/r3/{TEXT.md,DRAMATURGY.md,handoff.json}, runtime content/prologue_polish/dramaturgy.json без литературной правки;26/83 и реальные pry/reaction/restore подтверждены. Проверки миграции и ordinary-menu resume PASS; см.REPORT.

R08: интегрирована READY/frozen ART03_PASSAGE_FRESH_R1_20261011_FINAL из production/v8/art/PROLOGUE_ART03_PASSAGE/fresh_r1/{HANDOFF.md,manifest.json,closed.png,open.png}; источник ART03_PASSAGE_FRESH.md. Runtime-копии точны; CLOSED/OPEN со своей нарисованной подсветкой без шейдера. Отрисовка80/450, прежняя физика80/360, anchor/trigger сохранены; арены не менялись. Старые r1/r2 исключены.

R08 и финальные исправления:2cb76be. Промежуточный документальный checkpoint:38f63bb. Все продуктовые пакеты локально закреплены.

prologue_passage_smoke PASS225300_543 (все три комнаты/геометрия/Old Sluice). Реальные RU/EN бой→OPEN→W→2.1, JPEG в REPORT. После исправления выхода visibility-сигнала финальная игровая сессия exit0/без ERROR. story09_resume PASS225337_006 и announcement_resume PASS225303_826. Все собственные сессии штатно остановлены. Новых чатов/QA-циклов/субагентов нет. Остатка/зависимостей нет; полный новый проход/авторская приёмка не заявлены. Только локальная фиксация, без push.
