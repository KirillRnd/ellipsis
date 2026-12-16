extends RefCounted
const Focus := preload("res://scripts/adventure/AdventureFocus.gd")
## Parts of a main illustration that have no separate texture. Coordinates
## here are in ChapterCanvas space, like the anchors of the nearby sprites.
## Replaced paintings select their own paths, including empty work places.
const SHAPES := {
	"vh.05": [[426,455, 432,442, 448,433, 463,434, 477,442, 481,453,
		473,464, 454,473, 438,470, 427,464]],
	"secret.01": [[278,534, 278,339, 283,296, 297,254, 323,218, 360,186,
		408,161, 467,140, 524,132, 575,132, 631,140, 685,156, 727,179,
		768,211, 800,250, 816,298, 820,335, 820,534]],
	"secret.02/seam": [[469,525, 634,525, 634,535, 469,535]],
	"lev.03": [[302,451, 342,433, 383,433, 405,424, 432,412, 447,390,
		466,317, 479,316, 517,342, 556,355, 563,382, 573,433,
		541,449, 462,459, 400,454, 351,452]],
	"stores.04": [[885,485, 926,477, 926,485, 888,493],
		[886,510, 928,501, 928,508, 887,517]],
	"song.03": [[492,293, 520,293, 540,294, 541,264, 699,264, 736,261,
		778,254, 778,239, 788,237, 789,230, 806,229, 810,241, 813,298,
		806,306, 799,311, 795,342, 750,360, 713,368, 680,359, 637,357,
		628,338, 611,320, 584,316, 560,324, 540,348, 534,372, 519,370,
		510,353, 509,323, 495,314]],
	"song.03/11": [[630,182, 788,123, 794,146, 790,197, 767,229, 750,244,
		730,271, 667,255, 639,263]],
	"song.03/12": [[786,380, 802,350, 829,319, 847,303, 828,258, 840,246,
		850,250, 872,295, 917,277, 918,323, 878,349, 853,370, 835,397, 820,387]],
	"song.03/13": [[654,228, 781,238, 778,348, 753,356, 687,365, 655,347]],
	"song.02/13": [[304,423, 398,393, 437,379, 455,400, 469,388, 452,361,
		518,339, 567,329, 612,340, 655,367, 701,436, 763,519, 836,529,
		888,507, 878,491, 822,470, 840,448, 903,461, 922,503, 898,543,
		841,565, 782,566, 739,548, 689,513, 618,415, 573,391, 505,405,
		465,432, 403,453, 302,480]],
	"iout.02": [[290,542, 290,485, 296,469, 311,454, 329,447, 351,444,
		369,447, 388,457, 401,473, 405,486, 405,542]],
	"hub.04": [[277,367, 284,339, 277,327, 282,315, 293,294, 307,313,
		309,329, 301,339, 307,367], [341,332, 350,311, 364,297, 382,305,
		390,316, 399,326, 395,333, 380,336, 374,354, 387,363, 352,366, 365,355, 363,337]],
	"cat.02": [[485,562, 546,542, 620,524, 668,527, 643,560, 613,574, 541,572]],
	"cat.02/31": [[486,354, 496,334, 514,310, 550,289, 566,291, 595,309, 612,331,
		603,338, 581,317, 555,304, 535,310, 515,327, 493,358]],
	"cat.02/32": [[573,570, 600,541, 648,521, 686,511, 733,509, 744,518,
		687,525, 642,540, 611,577]],
	"cat.04": [[424,530, 436,509, 442,500, 459,502, 461,510, 450,518, 445,535]],
	"cat.04/33": [[386,522, 401,517, 442,527, 461,536, 450,546, 390,535]],
	"road.02": [[680,266, 679,176, 689,171, 691,155, 699,161, 702,174, 728,174,
		730,152, 757,153, 762,166, 788,165, 796,146, 804,157, 805,177,
		793,197, 759,251, 754,275, 734,273, 731,209, 717,199, 703,211, 702,268]],
	"line.05": [[821,409, 827,365, 821,350, 829,345, 836,316, 846,310, 855,318,
		861,333, 861,345, 868,352, 858,360, 864,410],
		[1009,410, 1019,366, 1013,351, 1026,343, 1022,319, 1039,309, 1054,321,
		1051,344, 1063,352, 1052,361, 1056,410],
		[858,396, 1008,394, 1012,408, 860,410]],
	"vh.01/empty": [[466,431, 542,430, 553,438, 477,438]],
	"vh.03/empty": [[668,431, 724,433, 744,446, 677,438]],
	"hub.01/empty": [[52,273, 89,246, 104,263, 103,461, 60,491, 53,488]],
	"camp.01/empty": [[172,536, 291,533, 295,570, 174,580]],
	"camp.02/empty": [[455,528, 472,528, 473,557, 455,558]],
	"war.07/30": [[517,473, 520,424, 536,402, 559,389, 582,383, 613,391,
		634,406, 649,430, 647,472]],
}

static var _paths := _prepare()


static func _prepare() -> Dictionary:
	var result := {}
	for key in SHAPES:
		result[key] = Focus.contours(SHAPES[key])
	return result


static func _paths_for(c, id: String) -> Array:
	if id == "secret.02" and not c.host.model.did("niche"): return _paths["secret.02/seam"]
	if c.host.model.absent(id): return _paths.get(id + "/empty", [])
	if c.outcome != "" and _paths.has(id + "/" + c.outcome): return _paths[id + "/" + c.outcome]
	return _paths.get(id, [])


static func visible(c, id: String) -> bool:
	match id:
		"vh.04": return c.host.model.did("vh.01") or c.host.model.absent("vh.01")
		"hub.03": return c.host.model.did("hub.02")
		"zoom-08.02": return c.host.model.did("wax")
		"varn.02": return c.host.model.did("varnWon")
		"lev.06": return c.host.model.did("lev.01")
		"after.02": return c.host.model.s.results.get("line") == "23"
		"stores.02": return c.host.model.s.results.get("lev") == "09"
		"song.02": return c.outcome in ["","13"]
		"court.04": return c.outcome != "17"
		"war.02","war.03": return c.outcome != "30"
		"court.05": return c.outcome != ""
		"gates.02": return c.host.model.has(c.host.model.LETTER) or c.host.model.did("tray")
	return true


static func target(c, p: Vector2) -> String:
	if c.rm.id == "secret" and not c.host.model.did("niche") and Geometry2D.is_point_in_polygon(p, _paths["secret.02/seam"][0]):
		return "secret.02"
	for x in c.rm.items:
		if not visible(c, x.id): continue
		for path in _paths_for(c, x.id):
			if Geometry2D.is_point_in_polygon(p, path): return x.id
	return ""


static func draw(c) -> void:
	for x in c.rm.items:
		if not c.hint and x.id != c.look_at: continue
		if not visible(c, x.id): continue
		var paths := _paths_for(c, x.id)
		for i in paths.size():
			c.focus.polygon(x.id, paths[i], "field/%s/%d" % [x.id, i])
