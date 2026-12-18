class_name RiverValley
extends ProceduralMap
## Karte „Flusstal“ (AP 4.16, 320 × 320 m): Ein Fluss teilt das Tal quer. Fahrzeuge kommen nur über drei
## Brücken, Soldaten zusätzlich durch zwei Furten. Dorf mit Kirche und Mühle an den Furten, Hecken und Wälder.
## Punktsymmetrisch (x, z) → (-x, -z), damit keine Seite bevorzugt ist.

const BRIDGES_X: Array[float] = [-90.0, 0.0, 90.0]
const FORDS_X: Array[float] = [-45.0, 45.0]
const RIVER_HALF_WIDTH := 11.0
const WATER_Y := -0.9
const DECK_Y := 0.45


func _build_layout() -> void:
	setup_navigation()
	var features: Array = [
		{"rect": Rect2(-60, 110, 120, 50), "height": 0.0, "blend": 20.0},
		{"rect": Rect2(-60, -160, 120, 50), "height": 0.0, "blend": 20.0},
	]
	for x in BRIDGES_X:
		features.append({"rect": Rect2(x - 8, -40, 16, 80), "height": 0.0, "blend": 8.0})
	features.append({"rect": Rect2(-480, -RIVER_HALF_WIDTH, 960, 2.0 * RIVER_HALF_WIDTH), "height": -3.2,
		"mode": "add", "blend": 6.0})
	for x in FORDS_X:
		features.append({"rect": Rect2(x - 7, -13, 14, 26), "height": 2.0, "mode": "add", "blend": 4.0})
	add_terrain(26.0, 3.5, features, 21)
	add_bounds()
	add_base(Teams.Team.BLUE, Vector3(0, 0, 133))
	add_base(Teams.Team.RED, Vector3(0, 0, -133))
	_build_river()
	for x in BRIDGES_X:
		add_bridge("Bridge%d" % roundi(x), Vector3(x, DECK_Y - 0.1, 0), 34.0, 9.0)
	add_supply_point("BridgeWest", "Brücke West", Vector3(-90, DECK_Y, 0))
	add_supply_point("BridgeCenter", "Brücke Mitte", Vector3(0, DECK_Y, 0))
	add_supply_point("BridgeEast", "Brücke Ost", Vector3(90, DECK_Y, 0))
	add_supply_point("Church", "Kirche", Vector3(45, 0, 30))
	add_supply_point("Mill", "Mühle", Vector3(-45, 0, -30))
	_build_village(1.0, "North")
	_build_village(-1.0, "South")
	_build_roads()
	_build_vegetation()


## Fluss in Abschnitten: tief zwischen den Übergängen, flach an den Furten, unter den Brücken ohne Fahrzeugsperre.
func _build_river() -> void:
	var cuts: Array[float] = [-160.0]
	for x in BRIDGES_X:
		cuts.append(x - 5.0)
		cuts.append(x + 5.0)
	for x in FORDS_X:
		cuts.append(x - 7.0)
		cuts.append(x + 7.0)
	cuts.append(160.0)
	cuts.sort()
	var z := -RIVER_HALF_WIDTH
	var width := 2.0 * RIVER_HALF_WIDTH
	for i in cuts.size() - 1:
		var from := cuts[i]
		var to := cuts[i + 1]
		var middle := (from + to) * 0.5
		var rect := Rect2(from, z, to - from, width)
		if _near_any(middle, BRIDGES_X, 5.5):
			# Unter der Brücke: niedrige Sperre, damit niemand unter der Fahrbahn durchs Flussbett läuft.
			add_water("UnderBridge%d" % i, rect, WATER_Y, false, true, 2.5, 1.0, false)
		elif _near_any(middle, FORDS_X, 7.5):
			add_water("Ford%d" % i, Rect2(from, z - 2.0, to - from, width + 4.0), WATER_Y, true, false, 3.0, 2.4, false)
		else:
			add_water("River%d" % i, rect, WATER_Y, true, true, 3.0, 2.4, false)
	# Fluss außerhalb des Spielfelds (nur Darstellung).
	add_water("RiverOuterWest", Rect2(-480, z, 320, width), WATER_Y, false, false, 3.0, 2.4, false)
	add_water("RiverOuterEast", Rect2(160, z, 320, width), WATER_Y, false, false, 3.0, 2.4, false)


func _build_village(side: float, suffix: String) -> void:
	var houses := [
		[Vector3(28, 0, 22), Vector3(8, 6, 7), 0.0, &"plaster"],
		[Vector3(36, 0, 42), Vector3(7, 5, 9), 90.0, &"brick"],
		[Vector3(58, 0, 20), Vector3(9, 6, 7), 0.0, &"plaster"],
		[Vector3(72, 0, 34), Vector3(7, 6, 7), 15.0, &"plaster"],
		[Vector3(26, 0, 56), Vector3(8, 5, 8), 0.0, &"brick"],
		[Vector3(54, 0, 58), Vector3(10, 5, 6), 0.0, &"plaster"],
	]
	for i in houses.size():
		var entry: Array = houses[i]
		var at: Vector3 = entry[0]
		add_house("House%s%d" % [suffix, i], Vector3(at.x * side, 0, at.z * side), entry[1], entry[2], entry[3])
	if side > 0.0:
		add_house("Church", Vector3(62, 0, 44), Vector3(9, 9, 15), 0.0, &"plaster")
		add_block("ChurchTower", Vector3(62, 0, 54), Vector3(4.5, 20, 4.5), &"plaster")
	else:
		add_house("Mill", Vector3(-62, 0, -44), Vector3(10, 7, 9), 0.0, &"brick")
		add_block("MillWheel", Vector3(-62, 0, -36), Vector3(1.0, 6, 6), &"wood")
	var hedges := [
		[Vector3(-110, 0, 60), Vector3(40, 1.4, 1.2)],
		[Vector3(-60, 0, 90), Vector3(1.2, 1.4, 30)],
		[Vector3(110, 0, 75), Vector3(30, 1.4, 1.2)],
		[Vector3(-20, 0, 70), Vector3(24, 1.4, 1.2)],
	]
	for i in hedges.size():
		var hedge: Array = hedges[i]
		var at: Vector3 = hedge[0]
		add_block("Hedge%s%d" % [suffix, i], Vector3(at.x * side, 0, at.z * side), hedge[1], &"hedge")


func _build_roads() -> void:
	for side in [1.0, -1.0]:
		add_road("MainRoad%d" % side, Vector3(0, 0, 122 * side), Vector3(0, 0, 17 * side), 7.0)
		add_road("WestRoad%d" % side, Vector3(-12 * side, 0, 100 * side), Vector3(-90 * side, 0, 17 * side), 6.0)
		add_road("EastRoad%d" % side, Vector3(12 * side, 0, 100 * side), Vector3(90 * side, 0, 17 * side), 6.0)


func _build_vegetation() -> void:
	var bounds := get_bounds()
	var keep_clear: Array[Rect2] = [
		Rect2(-62, 108, 124, 54), Rect2(-62, -162, 124, 54), Rect2(-170, -14, 340, 28),
		Rect2(-4, -160, 8, 320), Rect2(15, 15, 65, 50), Rect2(-80, -65, 65, 50),
	]
	add_vegetation("Grass", VegetationScatter.Kind.GRASS, bounds, 5200, 31, keep_clear, 150.0)
	add_vegetation("Bushes", VegetationScatter.Kind.BUSH, bounds, 260, 32, keep_clear)
	var forests: Array[Rect2] = [Rect2(-158, 25, 40, 80), Rect2(118, -105, 40, 80)]
	for i in forests.size():
		add_vegetation("Forest%d" % i, VegetationScatter.Kind.BROADLEAF, forests[i], 70, 40 + i, keep_clear, 400.0)
	var playfield: Array[Rect2] = [bounds.grow(4.0)]
	var outer := bounds.grow(OUTER_MARGIN)
	add_vegetation("OuterConifers", VegetationScatter.Kind.CONIFER, outer, 1400, 51, playfield, 450.0)
	add_vegetation("OuterBroadleaf", VegetationScatter.Kind.BROADLEAF, outer, 900, 52, playfield, 450.0)


static func _near_any(value: float, points: Array[float], distance: float) -> bool:
	for point in points:
		if absf(value - point) <= distance:
			return true
	return false
