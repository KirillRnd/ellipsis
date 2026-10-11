# PROLOGUE_STORY02 — отдельное обращение в контексте вступления

10 октября 2026 · редакция 1 · **READY_FOR_INTEGRATION** · авторская оценка: `not_reviewed`.

Один исправленный вариант RU/EN по [карточке STORY02](../../tasks/PROLOGUE_STORY02.md) и QA-P02 из [замечаний QA](../../../../review/v8/015_prologue/QA01/DEFECTS.md). [Полная машинная замена STORY01](handoff.json). Старый [пакет STORY01](../PROLOGUE_STORY01/TEXT.md) сохранён.

Изменён только отдельный обмен `workshop.astarim`. Вступление, короткий repeat, тексты стола и первого Чертежа, порядок сцен и действующие голосовые ID остаются прежними. Подача — статичные портреты и текст.

## Первый проход RU

### Вступление — сохранено

**АСТАРИМ:** Поток даёт миру цвет. Всё, до чего он не дотянулся, оседает в Море обломков.

**БЕСЦВЕТНЫЙ:** Поэтому я Бесцветный?

**АСТАРИМ:** Поэтому тебе открыт любой цвет. Начнём с Голубого.

Подсказка после разговора: **Откройте Чертёж на столе.**

### Необязательный клик по Астариму — исправленный обмен

**БЕСЦВЕТНЫЙ:** Почему с Голубого?

**АСТАРИМ:** Волна Голубого Резонатора расходится кругом. Её легко проследить. Чертёж на столе — открой его.

Повторное обращение в мастерской, без изменения:

**АСТАРИМ:** Чертёж на столе. Открой его.

Стол доступен сразу после вступления. Клик на Астарима не является обязательным условием его открытия.

### Стол — сохранено

Подпись: **ЧЕРТЁЖ**

Подсказка осмотра: **На столе Чертёж для расстановки приборов.**

Действие: **Открыть Чертёж.**

Первый клик по столу сразу открывает Чертёж, без предварительного окна осмотра или нового подтверждения.

### Первый Чертёж — сохранено

**АСТАРИМ:** Голубой Резонатор Мутея. Поставь его в первую вершину.

**БЕСЦВЕТНЫЙ:** Чертёж запомнит его?

**АСТАРИМ:** И прибор, и его место в порядке.

Инструкция: **Перетащите Голубой Резонатор справа в первую подсвеченную вершину.**

При неверном месте или попытке закрыть незавершённый урок: **Голубой нужен в первой вершине. Перетащите его в подсвеченное место.**

После правильного размещения, до закрытия: **Голубой в первой вершине. Чертёж готов — можно закрыть его.**

Закрытие готового документа ведёт в существующую 1.3. Эта цепочка описывает первое прохождение, не повтор уже выполненного урока при загрузке.

## First playthrough EN

### Entry — unchanged

**ASTYRIM:** The Stream gives color to the world. Everything beyond its reach settles in the Sea of Debris.

**COLORLESS:** Is that why I am Colorless?

**ASTYRIM:** That is why every color is open to you. We begin with Cyan.

After the dialogue: **Open the Blueprint on the table.**

### Optional click on Astyrim — corrected exchange

**COLORLESS:** Why Cyan first?

**ASTYRIM:** The Cyan Resonator's wave spreads in a circle. It's easy to follow. Open the Blueprint on the table.

Further click in the workshop, unchanged:

**ASTYRIM:** The Blueprint's on the table. Open it.

The table is available immediately after the entry dialogue. Talking to Astyrim is not required to open it.

### Table — unchanged

Label: **BLUEPRINT**

Inspect hint: **A Blueprint for arranging instruments lies on the table.**

Action: **Open the Blueprint.**

The first click opens the Blueprint directly, with no preliminary inspect window or additional confirmation.

### First Blueprint — unchanged

**ASTYRIM:** Muteya's Cyan Resonator. Place it in the first vertex.

**COLORLESS:** Will the Blueprint remember it?

**ASTYRIM:** Both the instrument and its place in the order.

Instruction: **Drag the Cyan Resonator from the right into the first, highlighted vertex.**

Incorrect placement or attempt to close the incomplete lesson: **The Cyan Resonator must be in the first vertex. Drag it into the highlighted slot.**

Correct placement, before closing: **The Cyan Resonator is in the first vertex. The Blueprint is ready. You can close it.**

Closing the ready document continues to the existing scene 1.3. This sequence describes the first playthrough, not a replay of a completed lesson after loading.

## Изменённые ключи и проверка

В `handoff.json` сохранён формат полной замены: корневой `events` читается существующим `workshop_dialogue`. Для runtime изменены только четыре значения:

- `events.workshop.astarim[0].text.ru`
- `events.workshop.astarim[0].text.en`
- `events.workshop.astarim[1].text.ru`
- `events.workshop.astarim[1].text.en`

Те же RU/EN строки синхронно обновлены в четырёх полях зеркального `dialogues[0].messages`. ID `click.1/click.2`, говорящие и voice ID `colorless/astarim` сохранены. Из служебных данных изменено имя пакета и добавлено `change_notes`; остальные поля STORY01 перенесены без изменений. Вступление `workshop.enter` и `workshop.astarim.repeat` совпадают с STORY01 целиком.

В обеих полных цепочках ученик спрашивает о Голубом, прямо названном в последней вступительной реплике. Круговую волну конкретного Голубого Резонатора впервые называет наставник в своём ответе. Ученик не предполагает заранее прибор, вершину, расстановку или уже состоявшееся действие. Реплика наставника описывает свойство волны, не утверждает, что игрок её уже выпустил. Инструкция о размещении остаётся после открытия Чертежа.

RU/EN перечитаны целиком, включая повтор обращения и прямой стол без NPC. JSON и голоса проверены, неизменённые данные сравнены со STORY01. Код, арт, звук, жесты, позы и раскадровка не менялись. Пакет передаётся PROLOGUE_DEV02 через [стену](../../wall/PROLOGUE/STORY.md); QA-P02 требует интеграции и повторной независимой проверки. Остальные замечания QA, игровой проход и авторская приёмка этим текстом не закрываются.

