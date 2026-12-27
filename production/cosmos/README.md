# Эллипс · Атолл второго фокуса

[Ellipse-Atoll.blend](Ellipse-Atoll.blend) — редактируемая сцена Blender 5.2.3 с упакованными материалами. После получения модели через Git LFS её можно открыть отдельно от репозитория. Все 37 текстур находятся в файле. Для их извлечения и сверки есть [materials.py](materials.py).

## Просмотр и редактирование

Используйте Cycles и F12. Маркеры на шкале времени переключают камеры.

| Кадр | Вид |
| --- | --- |
| 62–64 | Подход к атоллу, вид сбоку и проход между рифами |
| 66–68 | Эллипс целиком, Поток и три диска снаружи |
| 69–71 | Терминатор над Лиловым диском, циклон у Синего и ночь на Золотом |
| 72–74 | Атолл вблизи, сверху и причал на меловом утёсе |

В коллекции 23 находится 81 фрагмент атолла. Каждая из 27 исходных сеток используется трижды. Положение, ориентацию и размер можно менять у каждого объекта отдельно. Для правки формы одного экземпляра сначала сделайте его сетку независимой. У обломков в центре оставлен свободный проход. [Рисунок Р6](sources/R6.png) задаёт композицию до изменения масштаба.

Коллекция 25 объединяет атмосферу, два яруса облаков и тени. Отключайте её целиком для проверки света на дисках и морях. Погода зафиксирована в одном состоянии. В материалах освещение зависит от направления к оси Потока. Ночные огни условно показывают плотность поселений.

## Материалы

- [Исходники дисков](sources/discs) пронумерованы по [каноническому порядку](../../docs/ellipse_lore_bible_v1_0.md#23-канонический-порядок-дисков). Файл d07-groves.png задаёт лесопосадки на Зелёном. Для Фиолетового d13.png собирается в violet.png.
- [ancient.png](sources/ancient.png), [atoll.png](sources/atoll.png) и [limestone.png](sources/limestone.png) хранят исходные материалы древних конструкций и гавани.
- [Геометрия v10](../../docs/ellipse_geometry_blockout_v10.py) задаёт систему координат. Редактируемые объекты, материалы, камеры и свет сохранены в самой сцене.

## Получение текстур

Команды выполняются из корня проекта в PowerShell. Замените путь к Blender своим, если он отсутствует в PATH.

```powershell
git lfs pull --include="production/cosmos/Ellipse-Atoll.blend" origin
$blender = 'blender'
$scene = 'production/cosmos/Ellipse-Atoll.blend'
& $blender -b --factory-startup --python-exit-code 1 $scene -P production/cosmos/materials.py
```

Команда извлечёт исходные байты всех 37 PNG в `build/cosmos/packed`. Она не пересохраняет модель. Для самостоятельного изменения параметров и проверки воспроизводимости можно заново собрать материалы. Для этого нужны Python 3.11, NumPy, SciPy, Pillow и Numba. Побайтовая сверка чувствительна к версии кодировщика PNG.

```powershell
& $blender -b --factory-startup --python-exit-code 1 -P production/cosmos/atlas.py
python -B production/cosmos/fields.py
python -B production/cosmos/weather.py
& $blender -b --factory-startup --python-exit-code 1 $scene -P production/cosmos/materials.py -- --compare
```

[Атлас](atlas.py) формирует 16 замкнутых полос с двумя побережьями. [Генератор полей](fields.py) строит две текстуры моря и 15 служебных полос. [Генератор погоды](weather.py) вычисляет общее поле облачности. Для проверки скрипт собирает из него текстуру 12 288 × 1 792 в памяти Blender. Результаты этих команд остаются в `build/cosmos`.

## Игровые фоны

Из корня проекта с теми же переменными PowerShell можно повторить рендер в Blender 5.2.3. [horizons.py](horizons.py) ставит камеры и подключает [смягчение края атмосферы](soft_limb.py) в памяти. Исходная сцена и игровые файлы остаются на месте.

```powershell
& $blender -b --factory-startup --python-exit-code 1 $scene -P production/cosmos/horizons.py
node production/cosmos/skyline.cjs
```

Вторая команда нужна при изменении [контуров неба](skyline.json). Для неё нужны Node.js 24, Playwright и Chrome. При нестандартной установке задайте путь к Chrome в `CHROME_PATH`. Обе команды пишут результаты в `build/cosmos`.

| Файл | Использование в Godot |
|---|---|
| [orbit.png](../../godot/assets/prologue/flight/orbit.png) | Вид из второго фокуса. Крупные рифы отсечены, ближние обломки движутся отдельным слоем. |
| [descent.png](../../godot/assets/prologue/flight/descent.png) | Только снижение. Сектор 60° × 35° с центром на азимуте −81,6583°. При смене цели проверьте `VIOLET_YAW` и проекцию в [PrologueSky](../../godot/scripts/adventure/PrologueSky.gd). |
| [violet_orbit.png](../../godot/assets/chapter/r26/violet_orbit.png) | Вид из гавани. Поверхность и торцы родного диска скрыты. |
| [skyline.png](../../godot/assets/chapter/r26/skyline.png) | Одноканальный атлас просветов. При перекладке прямоугольников синхронизируйте `WINDOWS` в [VioletHorizon](../../godot/scripts/adventure/VioletHorizon.gd). |

### Камеры на Лиловом и Синем

Ключ Blender `-- --chapter` после `-P production/cosmos/horizons.py` оставляет только две новые панорамы. Без него получаются все виды. Скрипт ставит наблюдателя на фактическую поверхность меша у берега и временно исключает из кадра только родной диск. Атмосфера, море и соседние диски остаются. Между съёмками возвращается исходная видимость объектов.

Для нового вида укажите в [horizons.json](../../godot/chapter/horizons.json) имя основы, азимут и подъём в градусах, высоту дымки, контуры неба и вырезы под снасти. Запускайте из корня проекта.

```powershell
node production/cosmos/skyline.cjs build/cosmos/lilac_skyline.png lilac
node production/cosmos/skyline.cjs build/cosmos/azure_skyline.png azure
```

Четыре готовые текстуры `{lilac,azure}_{skyline,orbit}.png` лежат в `godot/assets/chapter/r26/`. Карты просветов упакованы по алфавиту с двухпиксельным зазором. Новый просвет требует пересборки только одного атласа.
