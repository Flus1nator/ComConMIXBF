class_name HarborTown
extends ProceduralMap
## Karte „Hafenstadt“ (AP 4.17, 300 × 360 m): Altstadt mit engen Gassen und Rathausplatz, im Osten Kais mit
## Containern und Kränen, eine Mole mit Leuchtturm ins Hafenbecken. Die Uferstraße ist der schnelle Weg.
## Spiegelsymmetrisch an z = 0 (Blau im Süden, Rot im Norden).

const SEA_X := 95.0
const WATER_Y := -1.6
## Höhe der Kaimauern an Kaikante und Mole (m), über der Stufenhöhe der Einheiten.
const KERB_HEIGHT := 1.0
const PLAZA := Rect2(-52, -20, 44, 40)
const MARKET := Rect2(-140, -18, 40, 36)
## Abstand der Containerterminal-Punkte von der Mittellinie (z).
const CONTAINER_POINT_Z := 80.0


func _build_layout() -> void:
	setup_navigation()
	var features: Array = [
		{"rect": Rect2(-70, 125, 140, 60), "height": 0.0, "blend": 15.0},
		{"rect": Rect2(-70, -185, 140, 60), "height": 0.0, "blend": 15.0},
		{"rect": Rect2(-150, -180, 245, 360), "height": 0.0, "blend": 25.0},
		{"rect": Rect2(SEA_X, -700, 600, 1400), "height": -6.0, "blend": 2.0},
		{"rect": Rect2(SEA_X - 1.0, -6, 41, 12), "height": 0.0, "blend": 1.0},
	]
	add_terrain(20.0, 0.6, features, 33)
	add_bounds()
	add_base(Teams.Team.BLUE, Vector3(0, 0, 150))
	add_base(Teams.Team.RED, Vector3(0, 0, -150))
	_build_sea()
	add_supply_point("TownHall", "Rathausplatz", Vector3(PLAZA.get_center().x, 0, 0))
	add_supply_point("MarketHall", "Markthalle", Vector3(-112, 0, 0))
	add_supply_point("Lighthouse", "Leuchtturm", Vector3(126, 0, 0))
	add_supply_point("ContainersNorth", "Containerterminal Nord", Vector3(84, 0, -CONTAINER_POINT_Z))
	add_supply_point("ContainersSouth", "Containerterminal Süd", Vector3(84, 0, CONTAINER_POINT_Z))
	add_house("TownHall", Vector3(-30, 0, -28), Vector3(18, 12, 10), 0.0, &"brick")
	add_block("MarketHallRoof", Vector3(-130, 0, 0), Vector3(14, 8, 30), &"brick")
	add_block("Lighthouse", Vector3(132, 0, 0), Vector3(4, 16, 4), &"plaster")
	_build_old_town()
	_build_harbor()
	_build_roads()
	_build_vegetation()


func _build_sea() -> void:
	add_water("HarborNorth", Rect2(SEA_X, -180, 150 - SEA_X, 174), WATER_Y, true, true, 6.0, 2.4, false)
	add_water("HarborSouth", Rect2(SEA_X, 6, 150 - SEA_X, 174), WATER_Y, true, true, 6.0, 2.4, false)
	add_water("HarborMoleEnd", Rect2(SEA_X + 40, -6, 150 - SEA_X - 40, 12), WATER_Y, true, true, 6.0, 2.4, false)
	add_water("SeaOuter", Rect2(150, -700, 600, 1400), WATER_Y, false, false, 3.0, 2.4, false)
	add_water("SeaOuterNorth", Rect2(SEA_X, -700, 150 - SEA_X, 520), WATER_Y, false, false, 3.0, 2.4, false)
	add_water("SeaOuterSouth", Rect2(SEA_X, 180, 150 - SEA_X, 520), WATER_Y, false, false, 3.0, 2.4, false)
	add_block("QuayWallNorth", Vector3(SEA_X - 0.6, WATER_Y - 3.0, -93), Vector3(1.2, 3.4, 174), &"concrete")
	add_block("QuayWallSouth", Vector3(SEA_X - 0.6, WATER_Y - 3.0, 93), Vector3(1.2, 3.4, 174), &"concrete")
	# Kaikante und Mole fallen steil ins Becken ab. Niedrige Kaimauern (höher als eine Stufe) halten Einheiten
	# oben, sonst rutschen sie im Gedränge den Hang hinab und stecken zwischen Hang und Wassersperre fest.
	for side in [-1.0, 1.0]:
		add_block("QuayRail%s" % ("N" if side < 0 else "S"), Vector3(SEA_X - 2.6, 0, side * 92.3),
			Vector3(0.5, KERB_HEIGHT, 175.3), &"concrete")
		add_block("MoleRail%s" % ("N" if side < 0 else "S"), Vector3(SEA_X + 18.5, 0, side * 4.9),
			Vector3(42.7, KERB_HEIGHT, 0.5), &"concrete")
	add_block("MoleRailEnd", Vector3(SEA_X + 39.6, 0, 0), Vector3(0.5, KERB_HEIGHT, 10.3), &"concrete")


## Häuserblöcke in einem Raster mit 9–12 m breiten Gassen, gespiegelt an z = 0.
func _build_old_town() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var index := 0
	var x := -138.0
	while x < 50.0:
		var z := 12.0
		while z < 118.0:
			var size := Vector3(rng.randf_range(11.0, 15.0), rng.randf_range(7.0, 15.0), rng.randf_range(11.0, 15.0))
			var center := Vector3(x + size.x * 0.5, 0, z + size.z * 0.5)
			if _is_free(center, size):
				var wall: StringName = &"plaster" if rng.randf() < 0.7 else &"brick"
				for side in [1.0, -1.0]:
					add_house("Block%d_%s" % [index, "S" if side > 0 else "N"], Vector3(center.x, 0, center.z * side),
						size, 0.0, wall)
				index += 1
			z += 24.0
		x += 24.0


func _is_free(center: Vector3, size: Vector3) -> bool:
	var rect := Rect2(center.x - size.x * 0.5, center.z - size.z * 0.5, size.x, size.z).grow(2.0)
	for blocked: Rect2 in [PLAZA, MARKET, Rect2(-150, -8, 300, 16), Rect2(-6, 0, 12, 180), Rect2(-75, 115, 150, 70)]:
		if rect.intersects(blocked) or rect.intersects(Rect2(blocked.position.x, -blocked.end.y, blocked.size.x,
				blocked.size.y)):
			return false
	return true


func _build_harbor() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for side in [1.0, -1.0]:
		var suffix := "S" if side > 0 else "N"
		for row in 3:
			for slot in 4:
				var stacked := 1 + int(rng.randf() < 0.5)
				var kind: StringName = &"container_red" if rng.randf() < 0.5 else &"container_blue"
				var at := Vector3(78 + row * 5.0, 0, side * (58 + slot * 13.5))
				# Freier Hof um den Nachschubpunkt, damit auch Fahrzeuge ihn einnehmen können.
				if absf(at.z - side * CONTAINER_POINT_Z) < 10.0:
					continue
				add_block("Container%s%d_%d" % [suffix, row, slot], at, Vector3(2.5, 2.6 * stacked, 12.0), kind)
		add_block("CraneTower%s" % suffix, Vector3(91, 0, side * 38), Vector3(2.0, 24, 2.0), &"painted_metal")
		var arm := add_block("CraneArm%s" % suffix, Vector3(97, 22, side * 38), Vector3(16, 1.4, 1.4), &"painted_metal")
		arm.collision_layer = 0
		add_block("Warehouse%s" % suffix, Vector3(78, 0, side * 22), Vector3(14, 9, 18), &"concrete")


func _build_roads() -> void:
	add_road("ShoreRoad", Vector3(68, 0, -175), Vector3(68, 0, 175), 9.0)
	add_road("MainStreet", Vector3(0, 0, -140), Vector3(0, 0, 140), 8.0)
	add_road("CrossStreet", Vector3(-145, 0, 0), Vector3(SEA_X + 38, 0, 0), 8.0)
	add_road("Plaza", Vector3(PLAZA.position.x, 0, 0), Vector3(PLAZA.end.x, 0, 0), PLAZA.size.y, &"concrete")


func _build_vegetation() -> void:
	var bounds := get_bounds()
	var playfield: Array[Rect2] = [bounds.grow(4.0), Rect2(SEA_X, -800, 800, 1600)]
	var outer := bounds.grow(OUTER_MARGIN)
	add_vegetation("OuterBroadleaf", VegetationScatter.Kind.BROADLEAF, outer, 700, 61, playfield, 450.0)
	add_vegetation("OuterBushes", VegetationScatter.Kind.BUSH, outer, 600, 62, playfield, 300.0)
	var parks: Array[Rect2] = [Rect2(-148, 40, 10, 70), Rect2(-148, -110, 10, 70)]
	for i in parks.size():
		add_vegetation("Park%d" % i, VegetationScatter.Kind.BROADLEAF, parks[i], 10, 70 + i, [], 400.0)
