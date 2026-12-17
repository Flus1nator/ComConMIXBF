extends GutTest
## Tests für die Unit-Basis (Daten, Team, Intents, Tod).

const UnitScene := preload("res://src/units/unit.tscn")

var _unit: Unit


func _make_unit(team: Teams.Team = Teams.Team.BLUE) -> Unit:
	var unit: Unit = UnitScene.instantiate()
	var data := UnitData.new()
	data.max_health = 80.0
	data.move_speed = 6.0
	data.acceleration = 1000.0
	unit.data = data
	unit.team = team
	add_child_autofree(unit)
	return unit


func before_each() -> void:
	_unit = _make_unit()


func test_health_comes_from_unit_data() -> void:
	assert_eq(_unit.health.max_health, 80.0)
	assert_true(_unit.is_alive())


func test_unit_joins_groups() -> void:
	assert_true(_unit.is_in_group("units"))
	assert_true(_unit.is_in_group("team_%d" % Teams.Team.BLUE))


func test_enemy_detection() -> void:
	var red := _make_unit(Teams.Team.RED)
	var blue := _make_unit(Teams.Team.BLUE)
	assert_true(_unit.is_enemy_of(red))
	assert_false(_unit.is_enemy_of(blue))
	assert_false(_unit.is_enemy_of(null))


func test_move_intent_sets_horizontal_velocity() -> void:
	_unit.move_direction = Vector3(1, 0, 0)
	var v := _unit.compute_velocity(Vector3.ZERO, 0.1, true)
	assert_almost_eq(v.x, 6.0, 0.001)
	assert_almost_eq(v.z, 0.0, 0.001)


func test_sprint_and_diagonal_limit() -> void:
	_unit.move_direction = Vector3(1, 0, 1)
	_unit.wants_sprint = true
	var v := _unit.compute_velocity(Vector3.ZERO, 0.1, true)
	assert_almost_eq(Vector2(v.x, v.z).length(), 6.0 * _unit.data.sprint_multiplier, 0.001)


func test_gravity_in_air_and_jump_on_floor() -> void:
	var falling := _unit.compute_velocity(Vector3.ZERO, 0.5, false)
	assert_lt(falling.y, 0.0)
	_unit.wants_jump = true
	var jumping := _unit.compute_velocity(Vector3.ZERO, 0.1, true)
	assert_eq(jumping.y, _unit.data.jump_velocity)


func test_clear_intents() -> void:
	_unit.move_direction = Vector3.FORWARD
	_unit.wants_sprint = true
	_unit.clear_intents()
	assert_eq(_unit.move_direction, Vector3.ZERO)
	assert_false(_unit.wants_sprint)


func test_death_emits_and_removes_unit() -> void:
	watch_signals(_unit)
	watch_signals(GameEvents)
	_unit.take_damage(1000.0)
	assert_signal_emitted(_unit, "unit_died")
	assert_signal_emitted(GameEvents, "unit_died")
	assert_true(_unit.is_queued_for_deletion())
