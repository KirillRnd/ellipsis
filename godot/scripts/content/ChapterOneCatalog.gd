class_name ChapterOneCatalog
extends RefCounted

const PATHS: Array[StringName] = [&"golden", &"gray", &"other"]
const PATH_NAMES := {
	&"golden": {"ru": "Золотой", "en": "Golden"},
	&"gray": {"ru": "Серый", "en": "Gray"},
	&"other": {"ru": "Другой", "en": "Other"},
}
# Stable IDs belong to content, not to its final screen layout or translated text.
const STORIES := {
	&"rahn_crossing": {
		"region": &"violet", "main_story": true, "name": "Переправа",
		"outcomes": {
			&"golden": "Восстановлен резонаторный механизм переправы.",
			&"gray": "Переправа расклинена и надёжно закреплена.",
			&"other": "Бесцветный и Рахн добрались до дальнего берега пешком. Паром остался у причала.",
		},
	},
	&"leviathan": {
		"region": &"violet", "main_story": false, "name": "Казна Левиафана",
		"outcomes": {
			&"golden": "Богатство вернулось в оборот города.",
			&"gray": "Город перешёл к обеспеченной товарами экономике.",
			&"other": "Сокровища остались в Левиафане; город выдаёт расписки на доли казны.",
		},
	},
	&"last_song": {
		"region": &"violet", "main_story": false, "name": "Последняя песня",
		"outcomes": {
			&"golden": "Портовая песня вновь стала живой общей традицией.",
			&"gray": "Знания кормчих стали практической навигационной системой.",
			&"other": "Бесцветный вышел в море без песни. За ним отправились другие.",
		},
	},
	&"rahn_white_flag": {
		"region": &"blue_violet", "main_story": true, "name": "Белый флаг",
		"outcomes": {
			&"golden": "Заключено публичное соглашение о проходе Красных при сохранении города.",
			&"gray": "Гражданский город и военный проход разделены.",
			&"other": "Письмо вернулось Рахну. Он сам отправился к воротам под белым флагом.",
		},
	},
	&"dead_ruler": {
		"region": &"blue_violet", "main_story": false, "name": "Мёртвый правитель",
		"outcomes": {
			&"golden": "Возведён новый правитель; государство вновь обрело единый центр.",
			&"gray": "Полномочия, печати и ответственность переданы учреждениям.",
			&"other": "Мёртвый правитель возвращён на трон. Аудиенции продолжаются.",
		},
	},
	&"river_city": {
		"region": &"blue", "main_story": false, "name": "Город у реки",
		"outcomes": {
			&"golden": "Новая вода питает каналы, сады и мельницы города.",
			&"gray": "Русло удерживают тяжёлые конструкции Старого Шлюза.",
			&"other": "Подготовленный город принял воду: улицы стали каналами, первые этажи — причалами.",
		},
	},
	&"war_histories": {
		"region": &"blue", "main_story": false, "name": "Две истории одной войны",
		"outcomes": {
			&"golden": "Общины собрали общую историю прошлого.",
			&"gray": "Установлены доказуемые факты; остальное осталось неизвестным.",
			&"other": "Обе реликвии разбиты. Общины отказались продолжать прежнюю вражду.",
		},
	},
	&"cathedral": {
		"region": &"blue", "main_story": false, "name": "Собор без свода",
		"outcomes": {
			&"golden": "Новая конструкция позволила осуществить большой замысел собора.",
			&"gray": "Собор завершён ниже и устойчивее.",
			&"other": "Леса сняты. Небо стало сводом законченного собора.",
		},
	},
	&"rahn_last_line": {
		"region": &"blue", "main_story": true, "name": "Последняя линия",
		"outcomes": {
			&"golden": "Наступление остановила общая оборона Синих и Золотых.",
			&"gray": "Направление наступления перекрыто материальными конструкциями.",
			&"other": "Бесцветный победил в отменённой гонке. Крон и Рыцарь остановили Рахна без него.",
		},
	},
}

# Art/scene production ledger: these entries do not claim the scenes are built.
const ADVENTURE_SCENES := {
	&"violet": ["V-A1", "V-A2", "V-A3", "V-A4", "V-A5"],
	&"blue_violet": ["BV-A1", "BV-A2", "BV-A3"],
	&"blue": ["B-A1", "B-A2", "B-A3", "B-A4", "B-A5", "B-A6", "B-A7", "B-A8"],
}
const DUNGEONS := {
	&"violet": ["V-D1", "V-D2"],
	&"blue_violet": ["BV-D1"],
	&"blue": ["B-D1", "B-D2", "B-D3", "B-D4", "B-D5", "B-D6"],
}


static func valid_outcome(story: StringName, path: StringName) -> bool:
	return STORIES.has(story) and PATHS.has(path) and STORIES[story]["outcomes"].has(path)
