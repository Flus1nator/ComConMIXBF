extends GutTest
## Tests für WeaponComponent und das Schießen über Unit-Intents (AP 1.11).

const UnitScene := preload("res://src/units/unit.tscn")


func _weapon_data() -> WeaponData:
	var data := WeaponData.new()
	data.damage = 30.0
	data.fire_rate = 1000.0
	data.max_range = 50.0
	data.magazine_size = 2
	data.reload_time = 0.2
	data.spread_degrees = 0.0
	return data


func _make_unit(team: Teams.Team, pos: Vector3, with_weapon: bool = false) -> Unit:
	var unit: Unit = UnitScene.instantiate()
	unit.team = team
	var data := UnitData.new()
	data.max_health = 100.0
	unit.data = data
	if with_weapon:
		var weapon := WeaponComponent.new()
		weapon.name = "Weapon"
		weapon.data = _weapon_data()
		unit.get_node("Head").add_child(weapon)
	add_child_autofree(unit)
	unit.global_position = pos
	return unit


func _fire(shooter: Unit) -> bool:
	return shooter.weapon.try_fire(shooter.get_eye_position(), Vector3.FORWARD, shooter)


func test_unit_finds_weapon() -> void:
	var shooter := _make_unit(Teams.Team.BLUE, Vector3.ZERO, true)
	assert_not_null(shooter.weapon)
	assert_eq(shooter.weapon.state.ammo, 2)


func test_hit_enemy_takes_damage() -> void:
	var shooter := _make_unit(Teams.Team.BLUE, Vector3.ZERO, true)
	var enemy := _make_unit(Teams.Team.RED, Vector3(0, 0, -10))
	await wait_physics_frames(2)
	watch_signals(shooter.weapon)
	assert_true(_fire(shooter))
	var params: Variant = get_signal_parameters(shooter.weapon, "fired")
	gut.p("DEBUG fired=%s shooter=%s enemy=%s" % [params, shooter.global_position, enemy.global_position])
	assert_eq(enemy.health.current_health, 70.0)
	assert_signal_emitted(shooter.weapon, "hit_unit")


func test_no_friendly_fire() -> void:
	var shooter := _make_unit(Teams.Team.BLUE, Vector3.ZERO, true)
	var friend := _make_unit(Teams.Team.BLUE, Vector3(0, 0, -10))
	await wait_physics_frames(2)
	assert_true(_fire(shooter))
	assert_eq(friend.health.current_health, 100.0)


func test_out_of_range_misses() -> void:
	var shooter := _make_unit(Teams.Team.BLUE, Vector3.ZERO, true)
	var enemy := _make_unit(Teams.Team.RED, Vector3(0, 0, -80))
	await wait_physics_frames(2)
	assert_true(_fire(shooter))
	assert_eq(enemy.health.current_health, 100.0)


func test_enemy_can_be_shot_dead() -> void:
	var shooter := _make_unit(Teams.Team.BLUE, Vector3.ZERO, true)
	shooter.weapon.data.magazine_size = 10
	shooter.weapon.state.ammo = 10
	var enemy := _make_unit(Teams.Team.RED, Vector3(0, 0, -10))
	await wait_physics_frames(2)
	watch_signals(enemy)
	for i in 4:
		_fire(shooter)
		shooter.weapon.state.cooldown = 0.0
	assert_signal_emitted(enemy, "unit_died")


func test_empty_magazine_reloads_automatically() -> void:
	var shooter := _make_unit(Teams.Team.BLUE, Vector3.ZERO, true)
	watch_signals(shooter.weapon)
	_fire(shooter)
	shooter.weapon.state.cooldown = 0.0
	_fire(shooter)
	assert_eq(shooter.weapon.state.ammo, 0)
	assert_signal_emitted(shooter.weapon, "reload_started")
	assert_false(_fire(shooter), "während des Nachladens kein Schuss")
	await wait_physics_frames(30)
	assert_eq(shooter.weapon.state.ammo, 2)
	assert_signal_emitted(shooter.weapon, "reload_finished")


func test_fire_intent_shoots_through_unit() -> void:
	var shooter := _make_unit(Teams.Team.BLUE, Vector3.ZERO, true)
	var enemy := _make_unit(Teams.Team.RED, Vector3(0, 0, -10))
	await wait_physics_frames(2)
	shooter.wants_fire = true
	await wait_physics_frames(2)
	shooter.wants_fire = false
	assert_lt(enemy.health.current_health, 100.0)


func test_reload_intent() -> void:
	var shooter := _make_unit(Teams.Team.BLUE, Vector3.ZERO, true)
	_fire(shooter)
	shooter.wants_reload = true
	await wait_physics_frames(1)
	assert_true(shooter.weapon.state.is_reloading())
	assert_false(shooter.wants_reload, "Intent wird verbraucht")


func test_clear_intents_stops_fire() -> void:
	var shooter := _make_unit(Teams.Team.BLUE, Vector3.ZERO, true)
	shooter.wants_fire = true
	shooter.wants_reload = true
	shooter.clear_intents()
	assert_false(shooter.wants_fire)
	assert_false(shooter.wants_reload)


func test_should_damage_rules() -> void:
	var blue := _make_unit(Teams.Team.BLUE, Vector3.ZERO)
	var red := _make_unit(Teams.Team.RED, Vector3(5, 0, 0))
	assert_true(WeaponComponent.should_damage(blue, red))
	assert_false(WeaponComponent.should_damage(blue, blue))
	assert_false(WeaponComponent.should_damage(blue, null))
	assert_true(WeaponComponent.should_damage(null, red))


func test_soldier_has_rifle() -> void:
	var soldier: Unit = preload("res://src/units/soldier/soldier.tscn").instantiate()
	add_child_autofree(soldier)
	assert_not_null(soldier.weapon)
	assert_eq(soldier.weapon.data.display_name, "Sturmgewehr")


func test_ammo_text() -> void:
	var shooter := _make_unit(Teams.Team.BLUE, Vector3.ZERO, true)
	var hud_script := preload("res://src/ui/direct_hud.gd")
	assert_eq(hud_script.ammo_text(shooter), "2 / 2")
	assert_eq(hud_script.ammo_text(null), "")
