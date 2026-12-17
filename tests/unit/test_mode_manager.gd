extends GutTest
## Tests für den ModeManager (Moduswechsel, Übernehmen, Zurückwechseln).

const ModeManagerScript := preload("res://src/core/mode_manager.gd")

var _manager: Node
var _unit: Node3D
var _other_unit: Node3D


func before_each() -> void:
	_manager = ModeManagerScript.new()
	_manager.transition_duration = 0.0
	_unit = Node3D.new()
	_other_unit = Node3D.new()
	add_child_autofree(_manager)
	add_child_autofree(_unit)
	add_child_autofree(_other_unit)


func test_starts_in_command_mode() -> void:
	assert_eq(_manager.mode, ModeManagerScript.Mode.COMMAND)
	assert_true(_manager.is_command_mode())
	assert_null(_manager.possessed_unit)


func test_possess_switches_to_direct_mode() -> void:
	watch_signals(_manager)
	var ok: bool = _manager.possess(_unit)
	assert_true(ok)
	assert_true(_manager.is_direct_mode())
	assert_eq(_manager.possessed_unit, _unit)
	assert_signal_emitted_with_parameters(
		_manager, "mode_changed", [ModeManagerScript.Mode.DIRECT, ModeManagerScript.Mode.COMMAND])
	assert_signal_emitted_with_parameters(_manager, "possessed_unit_changed", [_unit])


func test_possess_invalid_unit_is_rejected() -> void:
	var ok: bool = _manager.possess(null)
	assert_false(ok)
	assert_true(_manager.is_command_mode())
	assert_push_warning("ungültige Einheit")


func test_release_returns_to_command_mode() -> void:
	_manager.possess(_unit)
	watch_signals(_manager)
	_manager.release()
	assert_true(_manager.is_command_mode())
	assert_null(_manager.possessed_unit)
	assert_signal_emitted_with_parameters(
		_manager, "mode_changed", [ModeManagerScript.Mode.COMMAND, ModeManagerScript.Mode.DIRECT])


func test_release_in_command_mode_emits_nothing() -> void:
	watch_signals(_manager)
	_manager.release()
	assert_signal_not_emitted(_manager, "mode_changed")


func test_switch_directly_between_units_stays_direct() -> void:
	_manager.possess(_unit)
	watch_signals(_manager)
	_manager.possess(_other_unit)
	assert_eq(_manager.possessed_unit, _other_unit)
	assert_true(_manager.is_direct_mode())
	assert_signal_not_emitted(_manager, "mode_changed")


func test_removed_unit_releases_automatically() -> void:
	var doomed := Node3D.new()
	add_child(doomed)
	_manager.possess(doomed)
	doomed.free()
	assert_true(_manager.is_command_mode())
	assert_null(_manager.possessed_unit)


func test_old_unit_no_longer_triggers_release_after_switch() -> void:
	var first := Node3D.new()
	add_child(first)
	_manager.possess(first)
	_manager.possess(_unit)
	first.free()
	assert_true(_manager.is_direct_mode())
	assert_eq(_manager.possessed_unit, _unit)


func test_possess_action_emits_request_only_in_command_mode() -> void:
	watch_signals(_manager)
	var press := InputEventAction.new()
	press.action = "possess"
	press.pressed = true
	_manager._unhandled_input(press)
	assert_signal_emitted(_manager, "possess_requested")


func test_release_action_returns_to_command_mode() -> void:
	_manager.possess(_unit)
	var press := InputEventAction.new()
	press.action = "release"
	press.pressed = true
	_manager._unhandled_input(press)
	assert_true(_manager.is_command_mode())


func test_all_input_actions_exist() -> void:
	for action in ["cam_pan_forward", "cam_pan_back", "cam_pan_left", "cam_pan_right",
			"cam_zoom_in", "cam_zoom_out", "cam_rotate_left", "cam_rotate_right", "cam_rotate_drag",
			"cmd_select", "cmd_order", "cmd_add_to_selection", "possess", "release",
			"next_unit", "prev_unit", "move_forward", "move_back", "move_left", "move_right",
			"jump", "sprint", "crouch", "fire", "aim", "reload", "toggle_debug", "pause"]:
		assert_true(InputMap.has_action(action), "Input-Aktion fehlt: %s" % action)
