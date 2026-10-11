# DEV_AUTHOR_FIXES01

11 октября 2026. Единственный developer, codex/v8. R00–R07/R09/R10 по PROLOGUE_DEVELOPER_RESTART02 выполнены; R08 требует замены после нового отклонения fresh_r1 автором. Dirty дерево/история сохранены; чужие процессы не завершались.

- [x] R00/UI08: оформлены существующие DEV28 diff/PASS/семь exit0. Реализация принадлежит прежнему developer; повторная игра не запускалась.
- [x] R01 обычный курсор v7
- [x] R02 ориентация Ковырялки
- [x] R03 имя Астарима
- [x] R04 отклик Adventure-мишени
- [x] R05 пульсация спрайтов ×0.8
- [x] R06 линия Жёлтого при удержании
- [x] R07 анонс Фиолетового диска
- [ ] R08 ART03_PASSAGE — fresh_r1 отклонён, ожидается готовая frozen fresh_r2
- [x] R09 портреты по пояс
- [x] R10 STORY09 r3

[REPORT](../../../../review/v8/015_prologue/AUTHOR_FIXES01/REPORT.md). R00: dd616d1. Старые сцены/арены сохранены. G01/G02 вне очереди, не выполнены.

R01–R07/R09:79e1d42. R10:8059372. STORY09r3: docs/v8/narrative/PROLOGUE_STORY09/r3/{TEXT.md,DRAMATURGY.md,handoff.json}, runtime content/prologue_polish/dramaturgy.json без литературной правки;26/83 и реальные pry/reaction/restore подтверждены. Проверки миграции и ordinary-menu resume PASS; см.REPORT.

Исторический R08: интегрирована ART03_PASSAGE_FRESH_R1_20261011_FINAL, но затем автор прямо отклонил шлюзовый образ (userMessage01a12c88-88ed-7d52-8161-067449d54c29). Теперь нужен тканевый полог/вход в палатку. fresh_r1 сохранён в истории и пока в runtime; технические PASS ниже не закрывают R08. Арены не менялись.

R08 и финальные исправления:2cb76be. Промежуточный документальный checkpoint:38f63bb. Все продуктовые пакеты локально закреплены.

Исторические проверки r1: prologue_passage_smoke PASS225300_543; RU/EN бой→OPEN→W→2.1, JPEG в REPORT, final exit0/без ERROR. story09_resume PASS225337_006 и announcement_resume PASS225303_826. Все собственные сессии штатно остановлены. Полный новый проход/авторская приёмка не заявлены.

Единственная зависимость: production/v8/art/PROLOGUE_ART03_PASSAGE/fresh_r2 ещё содержит только BRIEF.md/generated_closed.png; нет open.png/HANDOFF.md/READY-manifest. Ждём готовую frozen revision по ART03_PASSAGE_FRESH.md от координатора; без опросов/новых игровых прогонов/генерации. Затем интеграция по НОВОМУ контракту (не автоматически геометрия r1), собственная проверка двух состояний/выхода и локальный коммит. Цель незавершена. Остальные правки не повторяются; новых чатов/QA-циклов/субагентов нет. Только локальная фиксация, без push.
