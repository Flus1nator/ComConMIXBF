extends GutTest
## Szenentest: Hauptszene stellt beide Teams auf.

const MainScene := preload("res://src/main/main.tscn")

var _main: Node3D


func before_all() -> void:
	_main = MainScene.instantiate()
	add_child(_main)


func after_all() -> void:
	ModeManager.release()
	_main.free()


func test_five_soldiers_per_team() -> void:
	assert_eq(_main.get_team_units(Teams.Team.BLUE).size(), 5)
	assert_eq(_main.get_team_units(Teams.Team.RED).size(), 5)


func test_teams_start_in_their_zones() -> void:
	for unit in _main.get_team_units(Teams.Team.BLUE):
		assert_gt(unit.global_position.z, 60.0, "Blauer Soldat nicht in der südlichen Startzone")
	for unit in _main.get_team_units(Teams.Team.RED):
		assert_lt(unit.global_position.z, -60.0, "Roter Soldat nicht in der nördlichen Startzone")


func test_possess_without_selection_does_nothing() -> void:
	_main.selection.clear_selection()
	ModeManager.possess_requested.emit()
	assert_true(ModeManager.is_command_mode())


func test_possess_request_takes_selected_soldier() -> void:
	var blue: Array = _main.get_team_units(Teams.Team.BLUE)
	_main.selection.select_units([blue[2]])
	ModeManager.possess_requested.emit()
	assert_eq(ModeManager.possessed_unit, blue[2])
	assert_true(ModeManager.is_direct_mode())
	assert_eq((ModeManager.possessed_unit as Unit).team, Teams.Team.BLUE)
	ModeManager.release()
