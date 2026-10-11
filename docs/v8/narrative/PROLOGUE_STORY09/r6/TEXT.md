# STORY09 — пролог до карты

12 октября 2026 · редакция 6 · **READY_FOR_AUTHOR_REVIEW** · frozen=true · текст оформлен по прямым авторским правкам.

Новая версия по прямому поручению автора: 4.2 — девять авторских реплик без изменений; 4.3 — четыре реплики про мародёра, физический подбор наследства на месте смерти и три реплики после получения Фиолетовых. [Драматургия](DRAMATURGY.md), [событийная передача](handoff.json). [Редакция 5](../r5/TEXT.md) и принятые прежние тексты сохранены. Остальные сцены перенесены без изменений. Игровой подбор требуется подключить разработчику.

Ориентир — [сцена с Рахном «На том берегу»](../../STORY03/SCENE.md). Канон — [лор 1.0](../../../../ellipse_lore_bible_v1_0.md) и прямые уточнения автора: три Фиолетовых в наследстве; Мутей, Хеневи и Раафа — нынешние владельцы одолженных учебных приборов.

Подача каждого блока — существующие статичные спрайты, портреты и голоса. Условия под заголовками не озвучиваются. Жестов, дополнительных поз и сценических перемещений нет. Обе реакции 1.3 альтернативны; уточнение о Ковырялке условное; короткие повторы доступны только через существующие обращения. Последние три блока — только голос Бесцветного.

## 1.1 — Мир за Морем обломков

Ключ: `workshop.enter`. Первый вход, prologue.workshop_introduction_complete=false. Сохранить завершение вступления, открыть свободный доступ к столу; NPC необязателен.

**RU**

**АСТАРИМ:** За Морем обломков есть целый мир, Бесцветный. Шестнадцать огромных дисков нанизаны на прут из Мёртвого металла. По ним тянутся дороги, на них стоят города. А вращает их Поток — живое существо, от которого мир получает свет и цвет.

**БЕСЦВЕТНЫЙ:** А наши обломки приходят оттуда?

**АСТАРИМ:** Да. Здесь рядом оказываются части зданий, между которыми когда-то было целое море. Я стараюсь узнавать, откуда они пришли. У каждого обломка своя история.

**БЕСЦВЕТНЫЙ:** Значит, у каждого есть родина. А у меня их сразу несколько?

**АСТАРИМ:** Твоя родина — здесь, в Море обломков. Ты вырос среди вещей разных цветов, и тебе не нужно выбирать один на всю жизнь. Можно учиться у разных мастеров.

**БЕСЦВЕТНЫЙ:** Учителя мне одного хватит.

**АСТАРИМ:** Тогда послушай своего учителя и попробуй чужие Резонаторы. Цвет распространяется волной света. Прибор позволяет её выпустить, а тебе предстоит выбрать место и момент.

**БЕСЦВЕТНЫЙ:** А когда попробую твои Фиолетовые?

**АСТАРИМ:** Дойдём и до Фиолетовых. Не спеши: каждый прибор чему-нибудь тебя научит. Начнём с Чертежа на столе — открой его.

**EN**

**ASTYRIM:** There's a whole world beyond the Sea of Debris, Colorless. Sixteen enormous discs are strung on a rod of Dead Metal. Roads run across them, cities stand upon them. And what turns them is the Stream—a living being that gives the world light and color.

**COLORLESS:** And that's where our debris comes from?

**ASTYRIM:** Yes. Fragments of buildings once separated by an entire sea end up side by side here. I try to find out where they came from. Every fragment has its own story.

**COLORLESS:** So each one has a homeland. Do I have several at once?

**ASTYRIM:** Your homeland is here, in the Sea of Debris. You grew up among things of different colors, and you don't have to choose one for life. You can learn from different masters.

**COLORLESS:** One teacher is enough for me.

**ASTYRIM:** Then listen to your teacher and try other people's Resonators. Color spreads as a wave of light. The instrument lets you release it; your task is to choose where and when.

**COLORLESS:** When do I get to try your Violet ones?

**ASTYRIM:** We'll get to Violet too. Take your time: every instrument has something to teach you. We'll start with the Blueprint on the table—open it.

## 1.1 — Почему чужие приборы

Ключ: `workshop.astarim`. Первый отдельный клик после вступления, до выхода из мастерской. Закрыть разговор, не открывать Чертёж автоматически.

**RU**

**БЕСЦВЕТНЫЙ:** Почему не начать с твоих?

**АСТАРИМ:** Мои ты уже видел в деле. А незнакомый прибор придётся сначала понять. У Голубого волна расходится кругом; за ней удобно наблюдать. С него и начнём.

**EN**

**COLORLESS:** Why not start with yours?

**ASTYRIM:** You've already seen mine at work. An unfamiliar instrument takes time to understand. Cyan's wave spreads in a circle; it's easy to observe. That's where we'll start.

## 1.1 — Повтор обращения

Ключ: `workshop.astarim.repeat`. Повторный клик; не повторять вступление. Вернуть управление.

**RU**

**АСТАРИМ:** Открой Чертёж на столе. Там начнём.

**EN**

**ASTYRIM:** Open the Blueprint on the table. We'll start there.

## 1.2 — Одолженный Голубой

Ключ: `prologue.first_blueprint.entry`. Первый открытый Чертёж; не повторять после prologue.first_blueprint_instruction_complete. Оставить документ открыт; размещение и закрытие определяются действительным уроком.

**RU**

**АСТАРИМ:** Этот Голубой я одолжил у Мутея для занятий. Поставь его в первую вершину.

**БЕСЦВЕТНЫЙ:** И он разрешил мне им пользоваться?

**АСТАРИМ:** Для этого и одолжил. Чертёж запомнит, куда ты его поставил и каким по счёту.

**EN**

**ASTYRIM:** I borrowed this Cyan Resonator from Muteya for our lessons. Put it in the first vertex.

**COLORLESS:** And he agreed to let me use it?

**ASTYRIM:** That's what the loan is for. The Blueprint will remember where you put it and its place in the order.

## 1.3 — Первая попытка без подсказки

Ключ: `prologue.cyan.entry`. Нерешённая Голубая мишень. Вернуть игровой ввод; промах не завершает урок.

**RU**

**АСТАРИМ:** Поставь Голубой напротив мишени. Его волна расходится кругом — ей надо дойти до цели.

**БЕСЦВЕТНЫЙ:** Сейчас выпускать?

**АСТАРИМ:** Не торопись. Посмотри на мишень, выбери момент и выпусти волну. И не вздумай использовать этот свой стальной лом: мы здесь учимся обращаться с Резонатором.

**EN**

**ASTYRIM:** Place Cyan opposite the target. Its wave spreads in a circle—it has to reach the target.

**COLORLESS:** Fire now?

**ASTYRIM:** Take your time. Look at the target, choose your moment and fire a wave. And don't even think of using that steel crowbar of yours: we're here to learn how to use a Resonator.

## 1.3 — Получилось самому

Ключ: `prologue.cyan.completion.wave`. Принят cyan_solved от cyan_target; сначала видимый результат; только исход wave. После ручного завершения — существующая арена room3, без второго результата.

**RU**

**БЕСЦВЕТНЫЙ:** Попал. Без твоей подсказки.

**АСТАРИМ:** Ты выбрал место и момент. Значит, в следующий раз сумеешь выбрать снова.

**EN**

**COLORLESS:** I hit it. Without your help.

**ASTYRIM:** You chose the position and the moment. That means you can choose them again next time.

## 1.3 — Знакомый инструмент

Ключ: `prologue.cyan.completion.pry`. Принят успешный pry_bypass от cyan_target; только исход pry, не неудачная попытка. Тот же переход room3; не объявлять освоение Голубой волны.

**RU**

**БЕСЦВЕТНЫЙ:** Я только проверил фиксатор. Он поддался.

**АСТАРИМ:** С помощью твоего лома, я полагаю. Здесь он годится. Но дальше будет цель, до которой рукой не достать.

**БЕСЦВЕТНЫЙ:** Тогда и выпущу волну.

**EN**

**COLORLESS:** I only tested the latch. It gave way.

**ASTYRIM:** With the help of your crowbar, I presume. It works here. But further on, there'll be a target you can't reach by hand.

**COLORLESS:** Then I'll use a wave.

## 1.4 — Учитель не уступает место

Ключ: `prologue.cyan.arena.entry`. Общий вход после любого исхода 1.3; не предполагать Голубое попадание. Существующие tutorial/movement/activate_arena; бой начинается после окна.

**RU**

**АСТАРИМ:** Теперь порази источник Голубой волной. Я буду мешать своими Фиолетовыми.

**БЕСЦВЕТНЫЙ:** Дай хотя бы поставить прибор.

**АСТАРИМ:** Проследи за моими волнами. Между ними будет просвет — там и поставишь. Научишься выбирать место даже тогда, когда тебе мешают.

**EN**

**ASTYRIM:** Now hit the source with a Cyan wave. I'll use my Violet ones to get in your way.

**COLORLESS:** At least let me place the instrument first.

**ASTYRIM:** Watch my waves. There'll be an opening between them—that's where you can place it. You'll learn to choose a position even when someone's getting in your way.

## 2.1 — Одолженный Зелёный

Ключ: `prologue.green.blueprint.entry`. Чертёж с полученным prologue-green-celtic. Сохранить обязательную вторую вершину и существующий выход room5.

**RU**

**АСТАРИМ:** Зелёный я одолжил у Хеневи. Его волна идёт по спирали. Поставь его во вторую вершину.

**БЕСЦВЕТНЫЙ:** Голубой оставляем?

**АСТАРИМ:** Да. Дальше тебе понадобятся оба.

**EN**

**ASTYRIM:** I borrowed the Green one from Henevi. Its wave follows a spiral. Put it in the second vertex.

**COLORLESS:** Are we keeping Cyan?

**ASTYRIM:** Yes. You'll need both next.

## 2.2 — Дойти до цели недостаточно

Ключ: `prologue.zg.entry`. Нерешённая resonance_target. Вернуть игровой ввод; не создавать Резонанс словом.

**RU**

**АСТАРИМ:** У этой мишени нужно свести круг Голубого и спираль Зелёного. Встреча волн создаёт Резонанс.

**БЕСЦВЕТНЫЙ:** А по отдельности они до неё доходят.

**АСТАРИМ:** Но не решают задачу. Попробуй заставить их встретиться именно там.

**EN**

**ASTYRIM:** Bring Cyan's circle and Green's spiral together at this target. When the waves meet, they create Resonance.

**COLORLESS:** They can reach it on their own.

**ASTYRIM:** But that won't solve it. Try to make them meet right there.

## 2.2 — Условное уточнение после Ковырялки

Ключ: `prologue.zg.pry_distance`. Только существующее условие при входе2.2; после entry, до ввода. Нейтральное уточнение до попытки; не осуждать прошлый исход.

**RU**

**АСТАРИМ:** До этой мишени Ковырялкой не достать. Здесь понадобятся волны.

**EN**

**ASTYRIM:** The pry tool can't reach this target. You'll need waves here.

## 2.2 — Цвет, которого нет среди приборов

Ключ: `prologue.zg.completion`. Реальный zg_discovered от resonance_target; после видимого результата. Ручное завершение сохранённой реакции -> room6.

**RU**

**БЕСЦВЕТНЫЙ:** Другой цвет. А приборов у меня всё ещё два.

**АСТАРИМ:** Это Резонанс Зелёного и Голубого. Ты получил его встречей двух волн.

**БЕСЦВЕТНЫЙ:** Значит, не обязательно искать ещё один Резонатор?

**АСТАРИМ:** Для этого цвета — нет. У тебя уже есть всё, что нужно.

**EN**

**COLORLESS:** A different color. But I still only have two instruments.

**ASTYRIM:** That's Green and Cyan Resonance. You made it by bringing two waves together.

**COLORLESS:** So I don't have to find another Resonator?

**ASTYRIM:** For this color, no. You already have what you need.

## 2.3 — Проверить найденное решение в бою

Ключ: `prologue.zg.arena.entry`. Обычный вход арены, до активации. Существующая карточка; создать zg и уничтожить оба источника, без фиксированной расстановки.

**RU**

**АСТАРИМ:** Уничтожь оба источника. Снова сведи круг и спираль, только теперь под моими Фиолетовыми волнами.

**БЕСЦВЕТНЫЙ:** Я уже знаю, где поставить приборы.

**АСТАРИМ:** Начни с того, что уже получилось. Если мои волны помешают, ищи другое место. Удачное решение не всегда подходит для следующего боя.

**EN**

**ASTYRIM:** Destroy both sources. Bring the circle and spiral together again, this time under my Violet waves.

**COLORLESS:** I already know where to place them.

**ASTYRIM:** Start with what worked before. If my waves get in the way, find another position. A good solution won't always suit the next fight.

## 3.1 — Одолженный Жёлтый

Ключ: `prologue.yellow.blueprint.entry`. Чертёж с полученным prologue-yellow-helios. Сохранить обязательную третью вершину, затем room8.

**RU**

**АСТАРИМ:** Жёлтый мы взяли у Раафы на время занятий. Поставь его в третью вершину.

**БЕСЦВЕТНЫЙ:** И после него — твои?

**АСТАРИМ:** Сначала научись направлять этот. Его волна идёт по прямой.

**EN**

**ASTYRIM:** We borrowed Yellow from Raafa for the lessons. Put it in the third vertex.

**COLORLESS:** And after that—yours?

**ASTYRIM:** First learn to aim this one. Its wave travels in a straight line.

## 3.2 — Кажущаяся простота

Ключ: `prologue.yellow.entry`. Нерешённая yellow_target. Вернуть ввод; сохранить существующий yellow_solved/result/complete без нового разговора успеха.

**RU**

**АСТАРИМ:** Направь Жёлтый так, чтобы волна прошла через мишень.

**БЕСЦВЕТНЫЙ:** С ним проще. Не надо ловить встречу двух волн.

**АСТАРИМ:** Пока цель перед тобой — да. Круг может дойти до неё с разных сторон, а прямая пройдёт мимо, если ошибёшься с направлением. Проверь его перед выпуском.

**EN**

**ASTYRIM:** Aim Yellow so its wave passes through the target.

**COLORLESS:** This one's easier. I don't have to make two waves meet.

**ASTYRIM:** As long as the target is in front of you, yes. A circle can reach it from different sides, but a straight line will pass it by if you aim the wrong way. Check your direction before firing.

## 3.3 — Менять решение под волнами

Ключ: `prologue.trio.entry`. Вступление третьей арены до её карточки. Полные шесть условий остаются в карточке/контексте; никаких новых условий выхода.

**RU**

**АСТАРИМ:** На поле держатся три прибора. Следующая установка вернёт тот, который ты поставил первым.

**БЕСЦВЕТНЫЙ:** Тогда верну Голубой и поставлю его в другом месте.

**АСТАРИМ:** Если он первый в очереди — получится. Следи за порядком: менять придётся под моими волнами.

**EN**

**ASTYRIM:** The field holds three instruments. The next placement returns the one you placed first.

**COLORLESS:** Then I'll bring Cyan back and place it somewhere else.

**ASTYRIM:** If it's first in the queue, that will work. Watch the order: you'll have to make changes under my waves.

## 4.1 — Вместо обещанного урока

Ключ: `prologue.order.entry`. До accepted yz_discovered; не предполагать неверный сохранённый порядок. Вернуть ввод; доступен Чертёж; правильный порядок можно не менять.

**RU**

**АСТАРИМ:** Осталось одно упражнение. Здесь нужен Резонанс Жёлтого и Зелёного: на Чертеже Жёлтый сразу перед Зелёным, а встреча их волн — у мишени.

**БЕСЦВЕТНЫЙ:** А после него — Фиолетовые?

**АСТАРИМ:** После него я попрошу тебя о другом. Сначала закончи здесь.

**EN**

**ASTYRIM:** One exercise remains. This needs Yellow and Green Resonance: Yellow immediately before Green in the Blueprint, and their waves meeting at the target.

**COLORLESS:** And after that—Violet?

**ASTYRIM:** After that, I'll ask something else of you. Finish this first.

## 4.1 — Карта для старого друга

Ключ: `prologue.order.completion`. Принят yz_discovered от ordered_target при правильном циклическом порядке; видимый результат уже показан. После ручного завершения — room11, сохранять reaction index и complete.

**RU**

**АСТАРИМ:** Урок окончен. Теперь выслушай меня, Бесцветный.

**АСТАРИМ:** Я собирал на карте города, от которых сюда приходили обломки. Узнавал здания, сопоставлял находки.

**БЕСЦВЕТНЫЙ:** А я думал, ты просто любишь старые камни.

**АСТАРИМ:** Я надеялся найти хотя бы один город, который ещё стоит. Но обломки складывались в путь разрушения: город за городом, почти до Таши-Ло.

**БЕСЦВЕТНЫЙ:** Ты хочешь, чтобы я туда пошёл?

**АСТАРИМ:** Отнеси карту Пеме Норбу. Он настоятель монастыря Таши-Ло и мой старый друг.

**БЕСЦВЕТНЫЙ:** Он тоже собирает камни?

**АСТАРИМ:** Он сумеет понять, что я нашёл. И не отмахнётся от тебя, когда ты назовёшь моё имя.

**БЕСЦВЕТНЫЙ:** Тогда лучше пойдём вместе. Ты расскажешь, а я понесу.

**АСТАРИМ:** Тебе придётся говорить за меня.

**БЕСЦВЕТНЫЙ:** Я могу не то сказать.

**АСТАРИМ:** Покажешь карту. Остальное Пема спросит сам.

**БЕСЦВЕТНЫЙ:** Ты уже решил, что я пойду один.

**АСТАРИМ:** Да. Мой путь здесь закончился. Осталось исполнить клятву.

**EN**

**ASTYRIM:** The lesson is over. Now hear me out, Colorless.

**ASTYRIM:** I marked the cities whose debris reached us on a map. I recognized buildings and compared what I found.

**COLORLESS:** And I thought you just liked old stones.

**ASTYRIM:** I hoped to find at least one city still standing. But the fragments traced a path of destruction: city after city, almost as far as Tashi-Lo.

**COLORLESS:** You want me to go there?

**ASTYRIM:** Take the map to Pema Norbu. He's the abbot of the monastery in Tashi-Lo, and an old friend of mine.

**COLORLESS:** Does he collect stones too?

**ASTYRIM:** He'll understand what I've found. And he won't turn you away when you tell him my name.

**COLORLESS:** Then we'd better go together. You can explain it, and I'll carry it.

**ASTYRIM:** You'll have to speak for me.

**COLORLESS:** I might say the wrong thing.

**ASTYRIM:** Show him the map. Pema will ask what else he needs to know.

**COLORLESS:** You've already decided I'll go alone.

**ASTYRIM:** Yes. My journey ends here. All that remains is to fulfill my oath.

## 4.2 — Принуждение к смертельной дуэли

Ключ: `prologue.astarim.battle.entry`. Первый разговор до боя с живой боевой сущностью Астарима-нежити; это не реплика после поражения. После ручного завершения — существующая активация настоящего боя, без выбора нового Пути или нового жеста.

**RU**

**АСТАРИМ:** Пока я жив, лицо моё открыто Потоку, а когда я умру, шлем мой достанется Эллипсу.

**АСТАРИМ:** Сейчас мы будем сражаться насмерть. Перед таким поединком полагается произнести клятву. Я начну, ты закончишь. «Пока я жив, лицо моё открыто Потоку…»

**БЕСЦВЕТНЫЙ:** Насмерть? Ты же собирался меня учить.

**АСТАРИМ:** Я и учу. Закончи фразу.

**БЕСЦВЕТНЫЙ:** Нет. Я не буду тебя убивать.

**АСТАРИМ:** Я уже мёртв, Бесцветный. Умер раньше, чем закончил твоё обучение. От меня остался только доспех. Скоро я забуду, кто ты такой.

**БЕСЦВЕТНЫЙ:** Значит, твоя привычка носить шлем?..

**АСТАРИМ:** Теперь ты понял. «Пока я жив, лицо моё открыто Потоку…»

**БЕСЦВЕТНЫЙ:** А когда я умру, шлем мой достанется Эллипсу.

**EN**

**ASTYRIM:** While I live, my face is open to the Stream; when I die, my helmet belongs to the Ellipse.

**ASTYRIM:** Now we will fight to the death. Before such a duel, the oath must be spoken. I'll begin, you finish. 'While I live, my face is open to the Stream…'

**COLORLESS:** To the death? You were supposed to teach me.

**ASTYRIM:** I am teaching you. Finish the sentence.

**COLORLESS:** No. I won't kill you.

**ASTYRIM:** I'm already dead, Colorless. I died before I finished teaching you. All that's left of me is the armor. Soon I'll forget who you are.

**COLORLESS:** So, your habit of always wearing a helmet?..

**ASTYRIM:** Now you understand. 'While I live, my face is open to the Stream…'

**COLORLESS:** And when I die, my helmet belongs to the Ellipse.

## 4.3 — Горький итог последнего урока

Ключ: `prologue.legacy.loss`. Только действительный AstyrimBoss.defeated; существующий видимый результат смерти, фаза loss. После четырёх реплик — вернуть управление и разрешить подбор предмета на сохранённом месте смерти в арене. Выдача при завершении разговора запрещена; Астарим не отвечает.

**RU**

**БЕСЦВЕТНЫЙ:** Ну вот. Теперь я умею убивать учителей.

**БЕСЦВЕТНЫЙ:** Отличный урок. Особенно последняя часть.

**БЕСЦВЕТНЫЙ:** Я всё ждал, когда ты перестанешь давать мне задания. Дождался.

**БЕСЦВЕТНЫЙ:** Ладно. Время побыть мародёром.

**EN**

**COLORLESS:** Well, there we are. Now I know how to kill teachers.

**COLORLESS:** An excellent lesson. Especially the last part.

**COLORLESS:** I kept waiting for you to stop giving me assignments. Got my wish.

**COLORLESS:** All right. Time to be a looter.

**Подбор наследства:** после фактической смерти Астарима на сохранённом месте смерти появляется один предмет, используя существующий pickable. Во время четырёх реплик подбор выключен. Затем игрок получает управление и подходит к предмету; фактический подбор однократно выдаёт три Фиолетовых и запускает следующий блок. Это не автоматическая выдача за окончание диалога. Если герой уже стоит на предмете, он должен выйти из области подбора и вновь войти в неё.

## 4.3 — После подбора наследства

Ключ: `prologue.legacy.received`. Только после фактического подбора предмета на месте смерти и однократной выдачи трёх Фиолетовых. После ручного завершения — существующий Чертёж; расстановка необязательна, закрытие ведёт room13.

**RU**

**БЕСЦВЕТНЫЙ:** Три Фиолетовых. Теперь мои.

**БЕСЦВЕТНЫЙ:** Столько раз просил их попробовать. Надо было точнее объяснить, чего я хочу.

**БЕСЦВЕТНЫЙ:** Ты бы сейчас сказал: сначала открой Чертёж.

**EN**

**COLORLESS:** Three Violet Resonators. Mine now.

**COLORLESS:** I asked to try them so many times. I should have been more specific about what I wanted.

**COLORLESS:** You'd tell me to open the Blueprint first.

## 4.4 — Начать с родины учителя

Ключ: `prologue.first_map.entry`. Наследство выдано, room12 завершён, фаза первой карты entry. После ручного завершения open_first_map; открытая карта без нового разговора поверх неё.

**RU**

**БЕСЦВЕТНЫЙ:** Пема Норбу. Монастырь Таши-Ло.

**БЕСЦВЕТНЫЙ:** До него ещё добраться надо.

**БЕСЦВЕТНЫЙ:** Начну с Фиолетового диска. С твоей родины, учитель.

**EN**

**COLORLESS:** Pema Norbu. The monastery in Tashi-Lo.

**COLORLESS:** I still have to get there.

**COLORLESS:** I'll start with the Violet disc. Your homeland, teacher.

## Повтор — Голубая мишень

Ключ: `prologue.cyan.inspect`. Осмотр Астарима после завершённого entry, пока исход не принят. Вернуть ввод.

**RU**

**АСТАРИМ:** Голубой — напротив мишени. Выбери момент и выпусти волну.

**EN**

**ASTYRIM:** Cyan goes opposite the target. Choose your moment and fire a wave.

## Повтор — встреча Голубого и Зелёного

Ключ: `prologue.zg.inspect`. Осмотр Астарима после завершённого entry, до успеха. Вернуть ввод.

**RU**

**АСТАРИМ:** Сведи круг Голубого и спираль Зелёного у мишени.

**EN**

**ASTYRIM:** Bring Cyan's circle and Green's spiral together at the target.

## Повтор — направление Жёлтого

Ключ: `prologue.yellow.inspect`. Осмотр Астарима после entry, до успеха. Вернуть ввод.

**RU**

**АСТАРИМ:** Проверь направление Жёлтого. Волна должна пройти через мишень.

**EN**

**ASTYRIM:** Check Yellow's direction. The wave has to pass through the target.

## Повтор — порядок Жёлтого и Зелёного

Ключ: `prologue.order.inspect`. Осмотр Астарима после entry, до успеха; правильный порядок может уже быть сохранён. Вернуть ввод; не повторять поручение.

**RU**

**АСТАРИМ:** Проверь Чертёж: Жёлтый сразу перед Зелёным. Затем сведи их волны у мишени.

**EN**

**ASTYRIM:** Check the Blueprint: Yellow immediately before Green. Then bring their waves together at the target.

## Подписи учебных приборов

Имена владельцев не входят в название модели. В существующем описании предмета используются две строки; если место допускает только одну подпись — объединённый вариант из handoff.json. Никакого задания по возврату предметов это не создаёт.

| Прибор RU / EN | Нынешний владелец RU / EN |
|---|---|
|Голубой Резонатор / Cyan Resonator|Одолжен у Мутея для занятий. / Borrowed from Muteya for lessons.|
|Зелёный Резонатор / Green Resonator|Одолжен у Хеневи для занятий. / Borrowed from Henevi for lessons.|
|Жёлтый Резонатор / Yellow Resonator|Одолжен у Раафы для занятий. / Borrowed from Raafa for lessons.|

## Сохранённые игровые условия

Все 14 комнат, существующие мишени и переходы сохраняются. В первом Чертеже Голубой обязателен в первой вершине, затем Зелёный во второй и Жёлтый в третьей. В 1.3 учитывается настоящий исход: Голубая волна или успешная Ковырялка. В 2.2 и 4.1 реакция идёт только после настоящего Резонанса у соответствующей мишени. В 4.1 порядок Жёлтый → Зелёный проверяется циклически; уже правильный порядок не требуется менять.

Полная карточка третьей арены сохраняется:

> Уничтожьте три Фиолетовых источника. Сделайте хотя бы четыре установки и оставьте на поле Голубой, Зелёный и Жёлтый. Направьте Жёлтый в центральную мишень; сделайте короткий залп и каскад, создайте Резонанс Зелёного и Голубого.

> Destroy all three Violet sources. Make at least four placements and leave Cyan, Green and Yellow on the field. Aim Yellow at the central target; fire a short volley and a cascade, and create a Green and Cyan Resonance.

Смерть — только результат настоящего боя; просьба снять шлем не добавляет взаимодействия и не исполняется добровольно. После смерти Астарим не говорит. Три Фиолетовых выдаются однократно при фактическом подборе предмета на месте смерти, после четырёх реплик; затем идут три реплики получения. Расстановка наследства необязательна. Первая карта открывается после разговора; её существующий выбор назначения сохраняется. Точные события, подсказки и совместимость сохранений перечислены в handoff.json. Проверка игрового исполнения не проводилась.



Авторское уточнение тона: лёгкая «пришибленность» Бесцветного означает чуть неадекватную логику и реакцию, а не растерянность. Намёк на стальной лом звучит до первой мишени; это предпочтение учителя, не запрет игровой альтернативы. Последняя реплика обозначает первый этап пути — Фиолетовый диск, родину Астарима. Дальняя цель остаётся прежней: Пема Норбу в Таши-Ло.


Пема Норбу сохранён как в редакции4: настоятель Таши-Ло и старый друг Астарима; лор1.0§10.4 оставляет конкретизацию должности и истории открытой. Клятва перед дуэлью использует лорную форму. В новой версии «Время побыть мародёром» непосредственно предшествует реальному подбору одного предмета на месте смерти. Автоматическая выдача при окончанииloss отменена; она происходит при фактическом подборе, после чего звучат три реплики получения.
