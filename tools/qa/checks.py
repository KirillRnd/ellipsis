"""A small, explicit selection of checks. No implicit whole-game runs."""
import os
import re
import shutil
import subprocess

if __package__:
    from .worktree import ROOT, changes
    from .scene_lookup import scene_scope
else:
    from worktree import ROOT, changes
    from scene_lookup import scene_scope

# Local, additional route checks, what the tests cannot establish.
SCOPES = {
    "cursor": ("field_cursor_smoke adventure_item_cursor violet_presets", "voyage_presets",
               "Хижина, круг, пасть. Сравнить силуэты и точку клика на разных фонах, с Tab и без него."),
    "crane": ("voyage_presets", "prologue_voyage_route",
              "Сразу проверяются пресеты. Погрузка вводом с --route. В voyage:boom найти крюк без Tab и проследить весь поворот."),
    "training": ("prologue_voyage_battles", "prologue_voyage_route",
                 "На площадке проверить читаемость учебных целей и границы арены в движении."),
    "flight": ("prologue_flight_smoke", "prologue_voyage_route",
               "Сравнить вид на Эллипс в покое и при снижении, посмотреть титр в движении."),
    "documents": ("prologue_voyage_documents", "chapter_handoff chapter_map_smoke",
                  "Сопоставить листы на столе, в руках и после перехода в главу."),
    "prologue": ("prologue_voyage_first voyage_presets", "prologue_voyage_route chapter_handoff",
                 "Убедиться, что после каждого действия понятен следующий шаг. Проверить обе очередности сборов."),
    "legacy": ("prologue_four_rooms_smoke", "",
               "Числовые входы относятся к прежнему прологу. Для нынешнего выбирайте voyage:…"),
    "adventure": ("chapter_adventure_input adventure_item_cursor", "prologue_voyage_route violet_journey",
                  "chapter_adventure_input проверяет общее поле на прежней сцене. Промах, переход с предметом и возврат проверить в прологе и r26."),
    "journal": ("chapter_journal_smoke", "chapter_handoff",
                "После Рахна заметить Журнал. Прочесть одну запись, проверить остальные после загрузки."),
    "ledger": ("violet_ledger_smoke", "violet_journey",
               "На весах и в книгах торговых домов проверить доступность каждой части крупного плана."),
    "bench": ("violet_bench_smoke", "violet_checkpoint",
              "Сопоставить нишу и верстак с мастерской. Осмотреть движение плиты."),
    "sight": ("violet_sight_smoke", "violet_journey",
              "Проверить видимость и совпадение зарубок в лодке и на причале."),
    "dialogue": ("ui_dialogue_layout_smoke violet_speech_smoke", "chapter_handoff",
                 "Прочесть затронутую сцену с выбором, прослушать голоса и переходы музыки."),
    "ui": ("scene_ui_contract_smoke violet_interface", "voyage_presets violet_presets",
           "Реальный размер текста, кнопки, наведение и границы поля в прологе и главе."),
    "violet": ("violet_presets", "violet_checkpoint violet_journey",
               "Прямой вход в затронутые состояния, читаемость предметов, переходов и последствий."),
    "siege": ("violet_presets", "lilac_journey", "Письмо, три перебежки, город и кормчий."),
    "palace": ("violet_presets", "lilac_palace", "Проверить преемников и соловьёв в обоих порядках."),
    "coast": ("violet_presets", "azure_journey path_bench", "Модель и верстак. Все шесть порядков попыток отдельно через azure_journey -- orders."),
    "mill": ("violet_presets", "mill_journey", "Отступление к обозу, перемены в шлюзе и на реке."),
    "houses": ("violet_presets", "war_journey", "Число латников при повторном входе и судьба старших."),
    "vaults": ("violet_presets", "cathedral_journey", "Гнёзда и открытый проход, модель и оба свода."),
    "well": ("violet_presets", "well_journey", "Пустые комнаты и ответный ход Ж/Ж."),
    "last": ("violet_presets", "front_journey last_road", "Отмена гонки, поворот Рыцаря, возвращение Крона. Весь путь отдельно через chapter_through."),
    "knots": ("violet_checkpoint", "violet_journey",
              "r26:d01/gap. Сравнить одиночное попадание, угасание и перестановку между залпами."),
    "beacon": ("chapter_r26_smoke", "violet_journey",
               "r26:beacon. Проверить доступность балласта до и после натяжения цепи."),
    "chapter": ("chapter_r26_smoke chapter_knowledge", "micro_journey chapter_through",
                "Различать проверку модели r26 и физическую доступность действий на экране."),
    "arena": ("leviathan_contact arena_shared_resonance_smoke", "leviathan_input prologue_voyage_battles",
              "Реальная скорость движения, визуальный источник урона и читаемость атак."),
    "mooring": ("violet_checkpoint", "sea_r26_input violet_journey",
                "Старая пристань и корабль. Проверить смену вида швартова, посадку и свободный возврат до выхода в море."),
    "sea": ("sea_r26_input", "sea_r26_mix violet_journey",
            "На воде проверить видимость препятствий, управление и звук."),
    "audio": ("audio_runtime_smoke", "chapter_mix violet_music_loops",
              "Прослушать переходы и швы циклов, проверить наложение голосов."),
    "save": ("progress_state_smoke", "chapter_handoff violet_checkpoint",
             "Загрузить сохранение до и после изменённого действия. Проверить последствия."),
}

# Components shared between features deliberately match several rules.
RULES = (
    (r"/(Court|Garden|LilacVoice)\.gd$", "palace"),
    (r"/(VioletSpeechFlow|VioletWaves|VioletJournal)\.gd$", "chapter"),
    (r"/(Lilac\w*|combat/Siege)\.gd$", "siege"),
    (r"/(Azure\w*|PathBench|Crossing\w*)\.gd$", "coast"),
    (r"/(Mill\w*|combat/Sluice|combat/Dredge)\.gd$", "mill"),
    (r"/(War(Voice)?|combat/Wardens)\.gd$", "houses"),
    (r"/(Cathedral\w*|combat/Vault)\.gd$", "vaults"),
    (r"/(Well\w*|combat/Lightwell)\.gd$", "well"),
    (r"/(LastRoad|Regatta\w*|FinalVoice|combat/(RaceTrial|FrontLine|Observatory))\.gd$", "last"),
    (r"Prologue(FourRoom|Presets)", "legacy"),
    (r"PhaseCursor|cursor_phase_compass|TutorialDiagram", "cursor"),
    (r"VoyageCrane|PrologueVoyage(Effects|Places)|VoyageCanvas|standing/b2/", "crane"),
    (r"Prologue(Voyage|Tutorial|Sky)|Voyage(Stage|Presets)|^godot/assets/prologue/", "prologue"),
    (r"PrologueVoyageBattles|VoyageDebris", "training"),
    (r"PrologueFlight", "flight"),
    (r"/documents/|ChapterMap", "documents"),
    (r"Adventure(Stage|Reading|Item)?\.|Chapter(Interface|Canvas|Waves)?\.|VoyageStage\.", "adventure"),
    (r"(Chapter|Violet)Journal|JournalGift|AdventureReading|UnreadBead|GlobalNavigationHud", "journal"),
    (r"Dialogue|Speech|Interlude", "dialogue"),
    (r"/ui/|SettingsMenu|AbilityHud|Tutorial(Diagram|Overlay)|ChapterInterface", "ui"),
    (r"/Violet\w*\.gd$|/assets/chapter/r26/", "violet"),
    (r"Violet(Bench|Plate)", "bench"),
    (r"Violet(Ledger|Scales)", "ledger"),
    (r"VioletSight", "sight"),
    (r"VioletHarbour", "mooring"),
    (r"Violet(Waves|Canvas|Actions|Locations)|membrane", "knots"),
    (r"Violet(Beacon|Waves|Actions|Locations)|beacon", "beacon"),
    (r"/chapter/r26\.json$|ChapterR26|/chapter/ChapterState|/qa/(chapter_routes_r26|r26_)", "chapter"),
    (r"/resonance/|Leviathan|/Arena\.gd|/PlayerController\.gd", "arena"),
    (r"/Sea(Course|Crossing|Passage|Sprites|Water)|/surf/", "sea"),
    (r"/audio/|/VioletSound|/ChapterSound", "audio"),
    (r"ProgressState|GameSession", "save"),
)


def scopes_for(path):
    if path.startswith("godot/tests/"):
        return []
    return [scope for pattern, scope in RULES if re.search(pattern, path, re.I)]


def test_file(test, root=ROOT):
    if (not re.fullmatch(r"[a-zA-Z0-9_]+", test)
            or test.endswith(("_benchmark", "_visual_capture"))):
        raise ValueError(f"Недопустимое имя headless-теста: {test}")
    return root / "godot" / "tests" / (test + ".gd")


def select(scopes, route=False, root=ROOT):
    tests = []
    for group in range(2 if route else 1):
        for scope in scopes:
            tests.extend(SCOPES[scope][group].split())
            if scope == "journal" and not group:
                # The handover and the matching test arrive together after 9.3.
                if (root / "godot/scripts/adventure/AdventureReading.gd").exists():
                    tests.append("reading_marks")
    return list(dict.fromkeys(tests))


def display_changes(args):
    if args.offset < 0:
        raise ValueError("--offset должен быть неотрицательным")
    items = changes(args.paths)
    print(f"HEAD → рабочее дерево · {len(items)} файлов. Функции по заголовкам Git и строкам объявлений.")
    for item in items[args.offset:args.offset+args.limit]:
        scopes = ",".join(scopes_for(item.path))
        detail = ", ".join(item.methods[:6])
        if len(item.methods) > 6:
            detail += f" … +{len(item.methods)-6}"
        print(f"{item.status} {item.path}" + (f" [{scopes}]" if scopes else "") + (f" · {detail}" if detail else ""))
    end = args.offset+args.limit
    if end < len(items):
        print(f"Ещё {len(items)-end} · --offset {end}")
    if items:
        print("Области по всем файлам:", ", ".join(sorted({s for i in items for s in scopes_for(i.path)})) or "—")
    return 0


def by_change(items):
    scopes = []
    tests = []
    unknown = []
    for item in items:
        path = item.path
        if path.endswith((".gd.uid", ".import")):
            path = path.rsplit(".", 1)[0]
        if re.fullmatch(r"godot/tests/\w+\.gd", path):
            name = path.split("/")[-1][:-3]
            if item.status != "D" and not name.endswith(("_visual_capture", "_benchmark")):
                tests.append(name)
            else:
                unknown.append(item.path)
            continue
        found = scopes_for(path)
        if found:
            scopes.extend(found)
        elif path.startswith("godot/"):
            unknown.append(item.path)
    return list(dict.fromkeys(scopes)), list(dict.fromkeys(tests)), unknown


def launch(tests, timeout, rooms=None):
    shell = shutil.which("pwsh") or shutil.which("powershell.exe")
    if os.name != "nt" or not shell:
        raise ValueError("Для запуска проекта нужен Windows PowerShell или pwsh на Windows.")
    if not (ROOT / "godot/.godot/global_script_class_cache.cfg").is_file():
        raise ValueError("Сначала импортируйте проект: tools\\godot.cmd --headless --path godot --import")
    cmd = [shell, "-NoProfile", "-NonInteractive", "-File", str(ROOT / "tools/run_v8_checks.ps1"),
           "-NamedTests", ",".join(tests), "-TimeoutSeconds", str(timeout)]
    if rooms:
        cmd.extend(["-VioletRooms", rooms])
    print(flush=True)
    return subprocess.run(cmd, cwd=ROOT).returncode


def plan(args):
    scopes = []
    tests = []
    unknown = []
    rooms = None
    if args.scope:
        scopes = list(dict.fromkeys(args.scope))
    elif args.scene:
        scopes = [scene_scope(args.scene)]
        if args.scene.startswith("r26:") and scopes != ["chapter"]:
            rooms = args.scene.split(":", 1)[1]
            tests.append("violet_presets")
        print(f"Сцена {args.scene} · область {scopes[0]}")
    elif args.changed is not None:
        items = changes(args.changed, details=False)
        scopes, tests, unknown = by_change(items)
        print(f"Изменено файлов: {len(items)}. Подбор по путям, только Godot. Проверьте охват.")
    else:
        if args.route:
            raise ValueError("--route применяется к области, сцене или изменениям.")
        tests = args.test
    selected = list(dict.fromkeys(select(scopes, args.route) + tests))
    if unknown:
        print(f"Без правила ({len(unknown)}):", ", ".join(unknown[:4]))
    if not selected:
        print("Нет подходящих проверок. Используйте --scope или --test.")
        return 2
    missing = [t for t in selected if not test_file(t).is_file()]
    if missing:
        raise ValueError("Отсутствуют тесты: " + ", ".join(missing))
    if scopes == ["cursor"] and not args.route and "violet_presets" not in tests:
        rooms = "port,d01/entry,d02/entry"
    print("Тесты:", ", ".join(selected))
    if rooms:
        print("Только для violet_presets:", rooms)
    for scope in scopes:
        print(f"Отдельно · {scope} · {SCOPES[scope][2]}")
    if not args.execute:
        print("План без запуска. Для выполнения добавьте --run.")
        return 0
    if unknown:
        raise ValueError("Неполный подбор. Выберите область через --scope или уточните файлы после --changed.")
    return launch(selected, args.timeout, rooms)


def positive(value):
    n = int(value)
    if n < 1:
        raise ValueError("positive number required")
    return n


def add_commands(commands):
    p = commands.add_parser("changes", help="Файлы, функции и предполагаемые области проверки")
    p.add_argument("paths", nargs="*", help="Пути относительно корня проекта")
    p.add_argument("--limit", default=16, type=positive)
    p.add_argument("--offset", default=0, type=int)
    p.set_defaults(run=display_changes)

    q = commands.add_parser("qa", help="Подобрать тесты. Исполнение только с --run")
    group = q.add_mutually_exclusive_group(required=True)
    group.add_argument("--scope", action="append", choices=SCOPES)
    group.add_argument("--scene", metavar="ID")
    group.add_argument("--changed", nargs="*", metavar="PATH", help="Все изменения или только указанные пути")
    group.add_argument("--test", action="append", metavar="NAME", help="Имя headless-теста без .gd")
    q.add_argument("--route", action="store_true", help="Добавить связанные маршрутные проверки")
    q.add_argument("--run", action="store_true", dest="execute", help="Запустить выбранные тесты")
    q.add_argument("--timeout", type=positive, default=180, help="Секунд на один тест")
    q.set_defaults(run=plan)
