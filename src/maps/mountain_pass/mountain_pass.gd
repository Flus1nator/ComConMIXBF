class_name MountainPass
extends ProceduralMap
## Karte „Gebirgspass“ (AP 4.18, 260 × 420 m): Basen in zwei Tälern, Serpentinen über einen Sattel mit
## Grenzfort, zwei Hochplateaus und zwei Schluchten als tiefer gelegene Abkürzung. Schnee auf den Gipfeln.
## Punktsymmetrisch (x, z) → (-x, -z).

const SADDLE_HEIGHT := 12.0
const PLATEAU_HEIGHT := 15.0
const GORGE_X := 55.0


func _build_layout() -> void:
	setup_navigation()
	var features: Array = [
		{"rect": Rect2(-130, -25, 260, 50), "height": SADDLE_HEIGHT, "mode": "add", "blend": 75.0},
		{"rect": Rect2(-118, -22, 38, 44), "height": PLATEAU_HEIGHT, "blend": 42.0},
		{"rect": Rect2(80, -22, 38, 44), "height": PLATEAU_HEIGHT, "blend": 42.0},
		# Schluchtwände flach genug für Fahrzeuge (mit dem Sattelhang unter 30°), sonst bleiben sie am Schluchtende hängen.
		{"rect": Rect2(-GORGE_X - 5, -80, 10, 160), "height": -6.0, "mode": "add", "blend": 26.0},
		{"rect": Rect2(GORGE_X - 5, -80, 10, 160), "height": -6.0, "mode": "add", "blend": 26.0},
		{"rect": Rect2(-22, -22, 44, 44), "height": SADDLE_HEIGHT, "blend": 10.0},
		{"rect": Rect2(-65, 160, 130, 50), "height": 0.0, "blend": 35.0},
		{"rect": Rect2(-65, -210, 130, 50), "height": 0.0, "blend": 35.0},
	]
	add_terrain(70.0, 2.5, features, 47, 34.0)
	add_bounds()
	add_base(Teams.Team.BLUE, Vector3(0, 0, 182))
	add_base(Teams.Team.RED, Vector3(0, 0, -182))
	add_supply_point("Fort", "Grenzfort", Vector3(0, 0, 0))
	add_supply_point("PlateauWest", "Plateau West", Vector3(-99, 0, 0))
	add_supply_point("PlateauEast", "Plateau Ost", Vector3(99, 0, 0))
	add_supply_point("GorgeWest", "Schlucht West", Vector3(-GORGE_X, 0, -40))
	add_supply_point("GorgeEast", "Schlucht Ost", Vector3(GORGE_X, 0, 40))
	_build_fort()
	_build_roads()
	_build_rocks()
	_build_vegetation()


## Grenzfort auf dem Sattel: Mauern mit Toren nach Norden und Süden, Ecktürme.
func _build_fort() -> void:
	var half := 17.0
	for side in [1.0, -1.0]:
		var suffix := "S" if side > 0 else "N"
		for part in [-1.0, 1.0]:
			add_block("FortWall%s%d" % [suffix, int(part)], Vector3(part * 11.5, 0, side * half), Vector3(11, 4, 1.5),
				&"rock")
		add_block("FortWallSide%s" % suffix, Vector3(side * half, 0, 0), Vector3(1.5, 4, 2.0 * half), &"rock")
		for corner in [-1.0, 1.0]:
			add_block("FortTower%s%d" % [suffix, int(corner)], Vector3(corner * half, 0, side * half), Vector3(4, 8, 4),
				&"rock")
	add_house("FortBarracks", Vector3(-8, 0, 0), Vector3(8, 5, 12), 0.0, &"plaster")


func _build_roads() -> void:
	var path: Array[Vector3] = [Vector3(0, 0, 168), Vector3(28, 0, 135), Vector3(-26, 0, 100), Vector3(24, 0, 62),
		Vector3(0, 0, 20)]
	for side in [1.0, -1.0]:
		for i in path.size() - 1:
			add_road("Serpentine%d_%d" % [int(side), i], path[i] * side, path[i + 1] * side, 7.0, &"sand")


func _build_rocks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 14:
		var at := Vector3(rng.randf_range(-120, 120), 0, rng.randf_range(30, 150))
		if absf(at.x) < 35.0:
			continue
		var size := Vector3(rng.randf_range(3, 7), rng.randf_range(2, 5), rng.randf_range(3, 7))
		var yaw := rng.randf() * 360.0
		add_block("Rock%dS" % i, at, size, &"rock", yaw)
		add_block("Rock%dN" % i, -at, size, &"rock", yaw)


func _build_vegetation() -> void:
	var bounds := get_bounds()
	var keep_clear: Array[Rect2] = [Rect2(-67, 158, 134, 54), Rect2(-67, -212, 134, 54), Rect2(-25, -25, 50, 50)]
	add_vegetation("Grass", VegetationScatter.Kind.GRASS, bounds, 3000, 81, keep_clear, 140.0)
	var woods: Array[Rect2] = [Rect2(-128, 40, 45, 110), Rect2(83, -150, 45, 110), Rect2(-128, -150, 30, 80),
		Rect2(98, 70, 30, 80)]
	for i in woods.size():
		add_vegetation("Wood%d" % i, VegetationScatter.Kind.CONIFER, woods[i], 90, 90 + i, keep_clear, 450.0)
	var playfield: Array[Rect2] = [bounds.grow(4.0)]
	add_vegetation("OuterConifers", VegetationScatter.Kind.CONIFER, bounds.grow(OUTER_MARGIN), 2200, 99, playfield, 500.0)
