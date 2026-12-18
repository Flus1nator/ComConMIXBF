extends GutTest
## Tests für Panzersteuerung durch den Spieler sowie Ein- und Aussteigen (AP 2.6).

const MainScene := preload("res://src/main/main.tscn")

var _main: Node3D


func before_all() -> void:
	ModeManager.transition_duration = 0.0
	_main = MainScene.instantiate()
	add_child(_main)


func after_all() -> void:
	ModeManager.release()
	ModeManager.transition_duration = 0.45
	_main.free()


func _blue_tank() -> Tank:
	for unit in _main.get_team_units(Teams.Team.BLUE):
		if unit is Tank:
			return unit
	return null


func test_vehicle_move_vector() -> void:
	var forward := Vector3.FORWARD
	assert_eq(PlayerController.vehicle_move_vector(forward, Vector2.ZERO), Vector3.ZERO)
	assert_true(PlayerController.vehicle_move_vector(forward, Vector2(0, -1)).is_equal_approx(Vector3.FORWARD))
	assert_true(PlayerController.vehicle_move_vector(forward, Vector2(0, 1)).is_equal_approx(Vector3.BACK))
	# A allein: Ziel links (−X), der Panzer dreht auf der Stelle nach links.
	assert_true(PlayerController.vehicle_move_vector(forward, Vector2(-1, 0)).is_equal_approx(Vector3.LEFT))
	# W + D: nach vorn rechts.
	var forward_right := PlayerController.vehicle_move_vector(forward, Vector2(1, -1))
	assert_gt(forward_right.x, 0.3)
	assert_lt(forward_right.z, -0.5)


func test_exit_and_enter_tank() -> void:
	var tank := _blue_tank()
	assert_not_null(tank)
	assert_true(ModeManager.possess(tank))
	var units_before: int = _main.get_team_units(Teams.Team.BLUE).size()

	assert_true(ModeManager.interact(), "Aussteigen")
	var soldier := ModeManager.possessed_unit as Unit
	assert_not_null(soldier)
	assert_false(soldier is Tank, "Spieler steuert jetzt den Soldaten")
	assert_false(tank.has_crew)
	assert_false(tank.ai_controller.is_active(), "Leerer Panzer ist untätig")
	assert_false(tank.can_be_possessed())
	assert_eq(_main.get_team_units(Teams.Team.BLUE).size(), units_before + 1)
	assert_lt(soldier.global_position.distance_to(tank.global_position), ModeManager.ENTER_DISTANCE)

	assert_eq(ModeManager.find_enterable_vehicle(soldier), tank)
	assert_true(ModeManager.interact(), "Einsteigen")
	assert_eq(ModeManager.possessed_unit, tank)
	assert_true(tank.has_crew)
	assert_eq(tank.crew, soldier)
	assert_false(soldier.is_inside_tree(), "Soldat sitzt im Panzer")
	assert_eq(_main.get_team_units(Teams.Team.BLUE).size(), units_before)
	ModeManager.release()
	assert_true(tank.ai_controller.is_active(), "Mit Besatzung übernimmt die KI wieder")


func test_cannot_enter_far_or_crewed_tank() -> void:
	var tank := _blue_tank()
	var soldier: Unit = _main.get_team_units(Teams.Team.BLUE)[0]
	assert_true(tank.has_crew)
	assert_false(tank.can_board(soldier), "Besetzter Panzer")
	assert_true(ModeManager.possess(soldier))
	soldier.global_position = tank.global_position + Vector3(30, 0, 0)
	assert_null(ModeManager.find_enterable_vehicle(soldier))
	assert_false(ModeManager.interact())
	ModeManager.release()


func test_aim_zooms_camera() -> void:
	var soldier: Unit = _main.get_team_units(Teams.Team.BLUE)[1]
	var camera := soldier.get_first_person_camera()
	var normal_fov := camera.fov
	soldier.ai_controller.deactivate()
	soldier.wants_aim = true
	await wait_physics_frames(30)
	assert_almost_eq(camera.fov, soldier.data.aim_fov, 0.5)
	soldier.wants_aim = false
	await wait_physics_frames(30)
	assert_almost_eq(camera.fov, normal_fov, 0.5)
	soldier.ai_controller.activate(soldier)
