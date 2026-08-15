# Эллипс — индекс промежуточных архивов ассетов

**Дата инвентаризации:** 2026-08-15
**Назначение:** быстрый реестр промежуточных ZIP-пакетов, уже собранных в ходе production пролога.
**Важно:** это не lore/GDD-документ и не реестр всех исходных генераций. Здесь перечислены именно собранные промежуточные архивы и точные имена файлов внутри них.

**Runtime-подготовка 2026-08-15:** архив `ellipse_prologue_sprites_alpha_cropped.zip`
повторно обработан после проверки внутренних отверстий и зазоров. Остаточные
зелёные chroma-key островки удалены у всех пяти Резонаторов; зелёный Celtic
обработан щадящим hard-key проходом с сохранением собственной зелёной палитры.
Проверенные runtime-копии находятся в `godot/assets/prologue/`.

---

## 1. `ellipse_prologue_sprites_alpha_cropped.zip`

**Назначение архива:** принятые изолированные игровые спрайты объектов пролога после удаления chroma-key, с настоящим alpha-каналом и cropped bounds.

**Содержимое:**

- `training_target_alpha_cropped.png` — тренировочная мишень Астарима для учебной арены.
- `resonator_purple_tyrian_alpha_cropped.png` — фиолетовый Резонатор с тирским / текстильным визуальным мотивом.
- `resonator_purple_lissajous_alpha_cropped.png` — фиолетовый Резонатор с мотивом Лиссажу.
- `resonator_yellow_helios_alpha_cropped.png` — жёлтый Резонатор с мотивом Гелиоса / солнечного диска.
- `resonator_green_celtic_alpha_cropped.png` — зелёный Резонатор с кельтско-друидическим мотивом.
- `resonator_cyan_babylon_alpha_cropped.png` — голубой / cyan Резонатор с нововавилонским мотивом.

**Использование:** Arena-пролог, обучение Резонаторам, тренировочные объекты.

---

## 2. `ellipse_prologue_5_assets.zip`

**Назначение архива:** предметные ассеты пролога для Adventure / инвентарного слоя: стол, физическая карта Астарима и Чертёж в свёрнутом и раскрытом состояниях.

**Содержимое:**

- `wood_table_background.png` — деревянный стол / предметная поверхность для показа карты и Чертежа.
- `rolled_map_scroll_alpha.png` — свёрнутая карта Астарима, RGBA.
- `rolled_blueprint_scroll_alpha.png` — свёрнутый Чертёж, RGBA.
- `astarim_map_sheet_alpha.png` — раскрытая физическая карта Астарима, RGBA.
- `blueprint_sheet_alpha.png` — раскрытый физический Чертёж, RGBA.

**Использование:** Adventure-пролог, предметное получение карты и Чертежа, физический инвентарь.

**Примечание:** отдельная анимация разворачивания карты/Чертежа в текущем production-подходе не требуется; используются готовые состояния предметов.

---

## 3. `ellipse_prologue_backgrounds_accepted.zip`

**Назначение архива:** три принятых полноэкранных фона пролога в формате 16:9.

**Содержимое:**

- `astarim_workshop_16x9.png` — мастерская / база Астарима в Море обломков; хабовая Adventure-сцена.
- `astarim_training_ground_16x9.png` — тренировочная площадка Астарима; фон перехода к учебной Arena-составляющей.
- `astarim_final_ship_16x9.png` — разрушенный корабль Фиолетового диска; фон финального эпизода пролога и боя с Астаримом.

**Использование:** художественные фоны Adventure/VN-сцен пролога. Персонажи и интерактивные предметы накладываются отдельными спрайтами.

---

## 4. `ellipse_astarim_3quarter_anchor_alpha_cropped.zip`

**Назначение архива:** два утверждённых базовых персонажных ассета Астарима после локального удаления chroma-key и обрезки по alpha.

**Содержимое:**

- `astarim_3quarter_alpha_cropped.png` — утверждённый полнофигурный 3/4 сценовый спрайт Астарима; источник его принятого визуального дизайна для Adventure/диалоговых сцен.
- `astarim_topdown_anchor_alpha_cropped.png` — утверждённый строгий top-down anchor Астарима; единственная нейтральная базовая стойка для Arena и источник для производства анимаций.

**Использование:**
- `astarim_3quarter_alpha_cropped.png` — Adventure / диалоговый слой;
- `astarim_topdown_anchor_alpha_cropped.png` — Arena/runtime и исходный anchor для сокращённого набора анимаций `move`, `resonator_action`, `defeat`.

**Важно:** базовая стойка не дублируется внутри action sheets — нейтральное состояние всегда берётся из `astarim_topdown_anchor_alpha_cropped.png`.

---

# Сводка

| Архив | Файлов | Роль |
|---|---:|---|
| `ellipse_prologue_sprites_alpha_cropped.zip` | 6 | Резонаторы и тренировочная мишень |
| `ellipse_prologue_5_assets.zip` | 5 | Карта, Чертёж и предметный стол |
| `ellipse_prologue_backgrounds_accepted.zip` | 3 | Три принятых фона пролога |
| `ellipse_astarim_3quarter_anchor_alpha_cropped.zip` | 2 | Принятые 3/4 и top-down базовые ассеты Астарима |

**Всего в четырёх текущих промежуточных архивах:** 16 файлов.

---

# Текущий смысл разбиения

Архивы разделены по production-функции, а не по одной общей папке:

```text
ellipse_prologue_backgrounds_accepted.zip
    → фоновые сцены

ellipse_prologue_5_assets.zip
    → предметный Adventure / inventory слой

ellipse_prologue_sprites_alpha_cropped.zip
    → изолированные игровые объекты и Резонаторы

ellipse_astarim_3quarter_anchor_alpha_cropped.zip
    → персонаж Астарим: сценовый master + Arena anchor
```

Следующие анимационные пакеты Астарима (`move`, `resonator_action`, `defeat`) в этот реестр пока не входят, потому что они ещё не собраны как финальные runtime-архивы.
