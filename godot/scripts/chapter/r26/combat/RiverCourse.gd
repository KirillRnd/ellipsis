extends RefCounted

## Координаты трёх лент живописи в долях ширины (233 × 699).
## Направление движения — от нижнего края листа к верхнему.
const AREA := SceneUiContract.ARENA_RECT
const SCALE := AREA.size.x / 233.0
const START := 655.0
const STRIPS := [
	"res://assets/chapter/r26/combat/racestart.png",
	"res://assets/chapter/r26/combat/raceisland.png",
	"res://assets/chapter/r26/combat/racefinish.png",
]
const GATES := [
	[Vector2(116, 575), Vector2(140, 501), Vector2(91, 422), Vector2(69, 350),
			Vector2(113, 277), Vector2(106, 193), Vector2(141, 127)],
	[Vector2(96, 575), Vector2(117, 509), Vector2(162, 432), Vector2(172, 352),
			Vector2(164, 271), Vector2(162, 194), Vector2(111, 105)],
	[Vector2(136, 591), Vector2(72, 515), Vector2(109, 435), Vector2(153, 366),
			Vector2(79, 284), Vector2(111, 193), Vector2(119, 105)]
]
const LEFT_CHANNEL := {2:62.0, 3:46.0, 4:51.0, 5:61.0}
const HALFWAY := [79.0, 61.0, 54.0]
const PACE := [149.0, 162.0, 181.0]
# Измеренные кромки воды. Тройка задаёт высоту на листе и два берега.
const SHORE := [
	[
		Vector3(0, 91, 170), Vector3(39, 72, 157), Vector3(80, 84, 150),
		Vector3(137, 86, 191), Vector3(193, 53, 166), Vector3(233, 68, 154),
		Vector3(261, 53, 171), Vector3(289, 22, 185), Vector3(314, 22, 164),
		Vector3(338, 23, 121), Vector3(381, 27, 109), Vector3(405, 20, 128),
		Vector3(445, 44, 183), Vector3(491, 70, 207), Vector3(545, 49, 184),
		Vector3(579, 49, 156), Vector3(593, 67, 153), Vector3(628, 55, 157),
		Vector3(655, 34, 157), Vector3(699, 39, 183)
	],
	[
		Vector3(0, 60, 142), Vector3(75, 82, 164), Vector3(110, 53, 158),
		Vector3(175, 27, 194), Vector3(220, 32, 191), Vector3(253, 24, 190),
		Vector3(307, 20, 209), Vector3(324, 18, 201), Vector3(353, 21, 208),
		Vector3(384, 17, 211), Vector3(442, 39, 196), Vector3(481, 48, 187),
		Vector3(533, 51, 178), Vector3(567, 48, 167), Vector3(610, 56, 170),
		Vector3(651, 39, 191), Vector3(699, 23, 206)
	],
	[
		Vector3(0, 81, 151), Vector3(93, 73, 163), Vector3(107, 60, 175),
		Vector3(140, 61, 168), Vector3(176, 55, 169), Vector3(227, 33, 129),
		Vector3(260, 26, 127), Vector3(290, 40, 162), Vector3(330, 61, 187),
		Vector3(383, 87, 181), Vector3(418, 62, 166), Vector3(449, 34, 182),
		Vector3(482, 24, 157), Vector3(534, 26, 115), Vector3(571, 23, 153),
		Vector3(605, 58, 181), Vector3(641, 53, 193), Vector3(678, 37, 177),
		Vector3(699, 21, 165)
	],
]
const ISLAND := [
	Vector3(135, 117, 118), Vector3(182, 98, 134), Vector3(226, 89, 140),
	Vector3(276, 84, 140), Vector3(366, 88, 140), Vector3(411, 96, 139),
	Vector3(440, 99, 127), Vector3(467, 113, 117)
]


static func cross_section(rows: Array, height: float) -> Vector2:
	for i in range(1, rows.size()):
		var end := Vector3(rows[i])
		if end.x >= height:
			var start := Vector3(rows[i - 1])
			var p := start.lerp(end, clampf(inverse_lerp(start.x, end.x, height), .0, 1.0))
			return Vector2(p.y, p.z)
	var tail := Vector3(rows.back())
	return Vector2(tail.y, tail.z)


static func river(section: int, height: float, branch: int) -> Vector2:
	var edges := cross_section(SHORE[section], height)
	if section == 1 and height >= 135 and height <= 467 and branch != 0:
		var isle := cross_section(ISLAND, height)
		if branch < 0: edges.y = isle.x
		else: edges.x = isle.y
	return Vector2.ONE * AREA.position.x + edges * SCALE


static func abscissa(section: int, gate: int, branch: int) -> float:
	var p := Vector2(GATES[section][gate])
	var x := float(LEFT_CHANNEL.get(gate, p.x)) if section == 1 and branch == -1 else p.x
	return AREA.position.x + x * SCALE
