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


func test_switch_unit_jumps_to_other_blue_soldier_in_direct_mode() -> void:
	var blue: Array = _main.get_team_units(Teams.Team.BLUE)
	_main.selection.clear_selection()
	ModeManager.possess(blue[0])
	var next: Unit = _main.switch_unit(1)
	assert_not_null(next)
	assert_ne(next, blue[0])
	assert_eq(next.team, Teams.Team.BLUE)
	assert_eq(ModeManager.possessed_unit, next)
	assert_true(ModeManager.is_direct_mode(), "kein Umweg über die Kommandoansicht")
	ModeManager.release()


func test_switch_unit_cycles_through_selection() -> void:
	var blue: Array = _main.get_team_units(Teams.Team.BLUE)
	_main.selection.select_units([blue[1], blue[3]])
	ModeManager.possess(blue[1])
	assert_eq(_main.switch_unit(1), blue[3])
	assert_eq(_main.switch_unit(1), blue[1])
	ModeManager.release()
	_main.selection.clear_selection()


func test_next_unit_action_emits_request_in_direct_mode_only() -> void:
	watch_signals(ModeManager)
	var press := InputEventAction.new()
	press.action = "next_unit"
	press.pressed = true
	ModeManager._unhandled_input(press)
	assert_signal_not_emitted(ModeManager, "switch_unit_requested")
	ModeManager.possess(_main.get_team_units(Teams.Team.BLUE)[0])
	ModeManager._unhandled_input(press)
	assert_signal_emitted_with_parameters(ModeManager, "switch_unit_requested", [1])
	ModeManager.release()


func test_huds_follow_mode() -> void:
	var command_hud: CommandHud = _main.get_node("Hud/CommandHud")
	var direct_hud: Control = _main.get_node("Hud/DirectHud")
	assert_eq(command_hud.selection, _main.selection)
	assert_true(command_hud.visible)
	assert_false(direct_hud.visible)
	ModeManager.possess(_main.get_team_units(Teams.Team.BLUE)[0])
	assert_false(command_hud.visible)
	assert_true(direct_hud.visible)
	ModeManager.release()
	assert_true(command_hud.visible)
