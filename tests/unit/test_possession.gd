extends GutTest
## Tests für Übernehmen/Zurückwechseln mit echten Soldaten (AP 1.9 + 1.10).

const SoldierScene := preload("res://src/units/soldier/soldier.tscn")

var _saved_duration: float
var _a: Unit
var _b: Unit


func before_all() -> void:
	_saved_duration = ModeManager.transition_duration
	ModeManager.transition_duration = 0.0


func after_all() -> void:
	ModeManager.transition_duration = _saved_duration


func before_each() -> void:
	_a = _make_soldier(Vector3(0, 0, 0))
	_b = _make_soldier(Vector3(5, 0, 0))


func after_each() -> void:
	ModeManager.release()


func _make_soldier(pos: Vector3) -> Unit:
	var soldier: Unit = SoldierScene.instantiate()
	add_child_autofree(soldier)
	soldier.global_position = pos
	return soldier


func test_possess_swaps_ai_for_player() -> void:
	assert_true(ModeManager.possess(_a))
	assert_false(_a.ai_controller.is_active(), "KI muss aus sein")
	assert_eq(ModeManager.player_controller.unit, _a)
	assert_true(ModeManager.is_direct_mode())
	assert_true(_a.get_first_person_camera().current, "Ego-Kamera muss aktiv sein")


func test_release_gives_control_back_to_ai() -> void:
	ModeManager.possess(_a)
	ModeManager.release()
	assert_true(_a.ai_controller.is_active())
	assert_false(ModeManager.player_controller.is_active())
	assert_false(_a.get_first_person_camera().current)
	assert_true(ModeManager.is_command_mode())


func test_release_emits_unit_released() -> void:
	ModeManager.possess(_a)
	watch_signals(ModeManager)
	ModeManager.release()
	assert_signal_emitted_with_parameters(ModeManager, "unit_released", [_a])


func test_switch_between_units() -> void:
	ModeManager.possess(_a)
	ModeManager.possess(_b)
	assert_true(_a.ai_controller.is_active(), "Erste Einheit wieder unter KI")
	assert_false(_b.ai_controller.is_active())
	assert_eq(ModeManager.player_controller.unit, _b)
	assert_true(ModeManager.is_direct_mode())


func test_exactly_one_active_controller_per_unit() -> void:
	ModeManager.possess(_a)
	var active := 0
	if _a.ai_controller.is_active():
		active += 1
	if ModeManager.player_controller.unit == _a:
		active += 1
	assert_eq(active, 1)


func test_death_while_possessed_returns_to_command_view() -> void:
	ModeManager.possess(_a)
	_a.take_damage(1000.0)
	await wait_process_frames(2)
	assert_true(ModeManager.is_command_mode())
	assert_null(ModeManager.possessed_unit)
	assert_false(ModeManager.player_controller.is_active())


func test_dead_unit_cannot_be_possessed() -> void:
	_a.health.take_damage(1000.0)
	assert_false(ModeManager.possess(_a))
	assert_push_warning("tot")


func test_ai_resumes_order_after_release() -> void:
	var ai := _a.ai_controller as AIController
	ai.move_to(Vector3(0, 0, -20))
	ModeManager.possess(_a)
	assert_false(ai.is_idle(), "Befehl bleibt beim Übernehmen erhalten")
	ModeManager.release()
	assert_eq(ai.get_current_order()["target"], Vector3(0, 0, -20))
	var agent := _a.get_node("NavigationAgent3D") as NavigationAgent3D
	assert_eq(agent.target_position, Vector3(0, 0, -20))


func test_player_look_turns_unit_instantly_and_clamps_pitch() -> void:
	ModeManager.possess(_a)
	var player := ModeManager.player_controller
	player.apply_look_delta(Vector2(600, 0))  # 90° nach rechts
	_a._apply_look(0.016)
	assert_almost_eq(_a.rotation.y, deg_to_rad(-90.0), 0.01)
	player.apply_look_delta(Vector2(0, -10000))  # weit nach oben
	assert_almost_eq(player.get_pitch(), deg_to_rad(player.max_pitch), 0.001)


func test_player_move_vector_follows_yaw() -> void:
	# Vorwärts (y = -1) ohne Drehung ist -Z, um 90° nach links gedreht -X.
	assert_almost_eq(PlayerController.move_vector(Vector2(0, -1), 0.0), Vector3(0, 0, -1), Vector3.ONE * 0.001)
	assert_almost_eq(PlayerController.move_vector(Vector2(0, -1), PI / 2.0), Vector3(-1, 0, 0), Vector3.ONE * 0.001)
	assert_almost_eq(PlayerController.move_vector(Vector2(1, -1), 0.0).length(), 1.0, 0.001)
