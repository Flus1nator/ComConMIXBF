extends GutTest
## Performance (AP 4.20): 120 Einheiten im Gefecht auf der größten Karte bleiben im Rahmen.

const SoldierData := preload("res://src/data/units/soldier.tres")
const TankData := preload("res://src/data/units/tank.tres")
const UNITS_PER_TEAM := 60
## Untergrenze im Headless-Lauf (Ziel sind 60; CI-Rechner sind langsam, daher großzügig).
const MIN_PHYSICS_FPS := 20.0


func test_staggered_ai_scans() -> void:
	var first := AIController.new()
	var second := AIController.new()
	add_child_autofree(first)
	add_child_autofree(second)
	assert_lte(first._scan_left, first.scan_interval)
	assert_true(first._scan_left != second._scan_left, "Zielsuche startet versetzt")


func test_hundred_twenty_units_on_largest_map() -> void:
	var info := MapCatalog.find(&"mountain_pass")
	var battle := MatchSetup.create_battle(info)
	add_child_autofree(battle)
	var map: GameMap = battle.call("get_map")
	var center := Vector3(0, 0, 0)
	for team in [Teams.Team.BLUE, Teams.Team.RED]:
		var points := map.get_spawn_points(team)
		var spawn := map.get_vehicle_spawn(team)
		for i in UNITS_PER_TEAM:
			var data: UnitData = TankData if i % 6 == 0 else SoldierData
			var base: Vector3 = spawn if data == TankData else points[i % points.size()]
			var offset := Vector3((i % 10) * 3.0 - 15.0, 0, (i / 10) * 3.0)
			battle.call("spawn_unit", data, team, Transform3D(Basis.IDENTITY, base + offset), center)
	await wait_physics_frames(30)
	var units: int = battle.get_tree().get_nodes_in_group("units").size()
	assert_gte(units, UNITS_PER_TEAM * 2, "alle Einheiten im Spiel")
	# Physik-Frames in 3 s zählen, ohne Nachholschritte: so viele schafft die Partie wirklich.
	var steps := Engine.max_physics_steps_per_frame
	Engine.max_physics_steps_per_frame = 1
	var start := Time.get_ticks_usec()
	var frames := 0
	while Time.get_ticks_usec() - start < 3000000:
		await get_tree().physics_frame
		frames += 1
	Engine.max_physics_steps_per_frame = steps
	var fps := frames / 3.0
	gut.p("%d Einheiten auf dem Gebirgspass: %.0f Physik-Frames pro Sekunde (headless)" % [units, fps])
	assert_gt(fps, MIN_PHYSICS_FPS)
