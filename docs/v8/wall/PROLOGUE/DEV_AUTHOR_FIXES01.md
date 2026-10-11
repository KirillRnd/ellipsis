# DEV_AUTHOR_FIXES01

11 октября 2026. Единственный developer, codex/v8. Цель активна: R00–R10 по PROLOGUE_DEVELOPER_RESTART02. Dirty дерево сохранено; чужие процессы не завершались.

- [x] R00/UI08: оформлены существующие DEV28 diff/PASS/семь exit0. Реализация принадлежит прежнему developer; повторная игра не запускалась.
- [x] R01 обычный курсор v7
- [x] R02 ориентация Ковырялки
- [x] R03 имя Астарима
- [x] R04 отклик Adventure-мишени
- [x] R05 пульсация спрайтов ×0.8
- [x] R06 линия Жёлтого при удержании
- [x] R07 анонс Фиолетового диска
- [ ] R08 ART03_PASSAGE
- [x] R09 портреты по пояс
- [x] R10 STORY09 r3

[REPORT](../../../../review/v8/015_prologue/AUTHOR_FIXES01/REPORT.md). R00: dd616d1. SHA следующих пакетов добавляются после локальной фиксации. Старые сцены/арены сохраняются. G01/G02 вне очереди. R08 принимает только frozen fresh_r1/fresh_r2 по ART03_PASSAGE_FRESH.md, старые r1/r2 исключены.

R01–R07/R09:79e1d42. R10:8059372. STORY09r3: docs/v8/narrative/PROLOGUE_STORY09/r3/{TEXT.md,DRAMATURGY.md,handoff.json}, runtime content/prologue_polish/dramaturgy.json без литературной правки;26/83 и реальные pry/reaction/restore подтверждены. Проверки миграции и ordinary-menu resume PASS; см.REPORT.

Единственная оставшаяся зависимость R08 — готовая fresh-передача художника. Не использован незавершённый closed.png/старые r1/r2; новых чатов/QA/субагентов нет. Цель активна до интеграции. Все собственные игровые сессии штатно остановлены, чужих процессов не касался.

STOP независимого пакета: fresh_r1 сейчас содержит BRIEF/closed/generated_closed/PROMPTS/package, но нет HANDOFF/manifest READY и open.png. Нужна выбранная frozen revision нового художника; интеграция и адресная проверка R08 остаются обязательными. Никакого ожидания промежуточного разрешения/возврата G01/G02.
