extends GutTest
## Tests für gezielte Angriffsbefehle, Lebensbalken und Zielmarkierung (AP 3b.3).

const SoldierScene := preload("res://src/units/soldier/soldier.tscn")
const TankScene := preload("res://src/units/tank/tank.tscn")
const HeliScene := preload("res://src/units/helicopter/helicopter.tscn")
const TankTrapScene := preload("res://src/buildings/tank_trap/tank_trap.tscn")

var _floor: StaticBody3D


func before_each() -> void:
	_floor = StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	shape.shape = box
	shape.position = Vector3(0, -0.5, 0)
	_floor.add_child(shape)
	add_child_autofree(_floor)


func _make_soldier(team: Teams.Team, pos: Vector3, active: bool = true) -> Unit:
	var soldier: Unit = SoldierScene.instantiate()
	soldier.team = team
	var data: UnitData = soldier.data.duplicate()
	data.reaction_time = 0.0
	data.aim_error_degrees = 0.0
	soldier.data = data
	soldier.position = pos
	add_child_autofree(soldier)
	if not active:
		soldier.ai_controller.deactivate()
	return soldier


func test_health_bar_math() -> void:
	assert_eq(StatusMarkers.health_ratio(50.0, 100.0), 0.5)
	assert_eq(StatusMarkers.health_ratio(-5.0, 100.0), 0.0)
	assert_eq(StatusMarkers.health_ratio(10.0, 0.0), 0.0)
	assert_eq(StatusMarkers.bar_color(1.0), StatusMarkers.COLOR_OK)
	assert_eq(StatusMarkers.bar_color(0.21), StatusMarkers.COLOR_OK)
	assert_eq(StatusMarkers.bar_color(0.2), StatusMarkers.COLOR_LOW, "ab 20 % Rest rot")
	assert_eq(StatusMarkers.bar_color(0.05), StatusMarkers.COLOR_LOW)


func test_selected_unit_shows_shrinking_health_bar() -> void:
	var unit := _make_soldier(Teams.Team.BLUE, Vector3(40, 0.1, 40), false)
	assert_not_null(unit.status_markers)
	assert_false(unit.status_markers.is_health_visible(), "unausgewählt kein Balken")
	unit.set_selected(true)
	assert_true(unit.status_markers.is_health_visible())
	assert_almost_eq(unit.status_markers.get_fill_ratio(), 1.0, 0.001)
	unit.take_damage(unit.health.max_health * 0.5)
	assert_almost_eq(unit.status_markers.get_fill_ratio(), 0.5, 0.001, "Balken schrumpft")
	assert_eq(unit.status_markers.get_fill_color(), StatusMarkers.COLOR_OK)
	unit.take_damage(unit.health.max_health * 0.35)
	assert_eq(unit.status_markers.get_fill_color(), StatusMarkers.COLOR_LOW, "unter 20 % rot")
	unit.set_selected(false)
	assert_false(unit.status_markers.is_health_visible())


func test_explicit_target_beats_closer_enemy() -> void:
	var blue := _make_soldier(Teams.Team.BLUE, Vector3.ZERO)
	var near := _make_soldier(Teams.Team.RED, Vector3(0, 0.1, -8), false)
	var far := _make_soldier(Teams.Team.RED, Vector3(6, 0.1, -20), false)
	near.health.setup(5000.0)
	far.health.setup(5000.0)
	var ai := blue.ai_controller as AIController
	ai.attack(far)
	await wait_physics_frames(20)
	assert_eq(ai.target, far, "befohlenes Ziel, nicht das nähere")
	assert_eq(ai.get_attack_target(), far)


func test_new_target_overwrites_old_order() -> void:
	var blue := _make_soldier(Teams.Team.BLUE, Vector3(-40, 0.1, 0))
	var a := _make_soldier(Teams.Team.RED, Vector3(-40, 0.1, -15), false)
	var b := _make_soldier(Teams.Team.RED, Vector3(-30, 0.1, -15), false)
	var ai := blue.ai_controller as AIController
	ai.move_to(Vector3(-40, 0, 30))
	ai.attack(a)
	ai.attack(b)
	assert_eq(ai.get_attack_target(), b)
	assert_eq(ai._orders.size(), 1, "nur der letzte Befehl bleibt")


func test_picks_next_target_after_kill() -> void:
	var blue := _make_soldier(Teams.Team.BLUE, Vector3(40, 0.1, -40))
	var first := _make_soldier(Teams.Team.RED, Vector3(40, 0.1, -55), false)
	var second := _make_soldier(Teams.Team.RED, Vector3(48, 0.1, -55), false)
	second.health.setup(5000.0)
	var ai := blue.ai_controller as AIController
	ai.attack(first)
	await wait_physics_frames(2)
	first.take_damage(10000.0)
	await wait_physics_frames(10)
	assert_eq(ai.get_attack_target(), second, "nächstes Ziel selbst gewählt")


func test_order_ends_without_further_targets() -> void:
	var blue := _make_soldier(Teams.Team.BLUE, Vector3(-40, 0.1, -40))
	var only := _make_soldier(Teams.Team.RED, Vector3(-40, 0.1, -55), false)
	var ai := blue.ai_controller as AIController
	ai.attack(only)
	await wait_physics_frames(2)
	only.take_damage(10000.0)
	await wait_physics_frames(10)
	assert_true(ai.is_idle())


func test_chases_target_out_of_range() -> void:
	var blue := _make_soldier(Teams.Team.BLUE, Vector3(0, 0.1, 60))
	var red := _make_soldier(Teams.Team.RED, Vector3(0, 0.1, 10), false)
	var ai := blue.ai_controller as AIController
	ai.attack(red)
	await wait_physics_frames(5)
	assert_eq(ai.state, AIController.State.MOVE)
	assert_lt(blue.move_direction.z, -0.5, "läuft auf das Ziel zu")


func test_order_attack_skips_useless_weapons_and_walks_to_tank_trap() -> void:
	var orders := CommandOrders.new()
	add_child_autofree(orders)
	var tank: Unit = TankScene.instantiate()
	tank.position = Vector3(70, 0.2, 70)
	add_child_autofree(tank)
	var soldier := _make_soldier(Teams.Team.BLUE, Vector3(75, 0.1, 70))
	var heli: Unit = HeliScene.instantiate()
	heli.team = Teams.Team.RED
	heli.position = Vector3(70, 20, 50)
	add_child_autofree(heli)
	heli.ai_controller.deactivate()
	await wait_physics_frames(1)
	assert_eq(orders.order_attack([tank, soldier], heli), 1, "Panzer kann Hubschrauber nicht treffen")
	assert_eq((soldier.ai_controller as AIController).get_attack_target(), heli)
	var trap: Building = TankTrapScene.instantiate()
	trap.team = Teams.Team.RED
	trap.position = Vector3(80, 0, 60)
	add_child_autofree(trap)
	assert_eq(orders.order_attack([soldier], trap), 0, "Gewehr wirkt nicht gegen die Panzersperre")
	assert_eq((soldier.ai_controller as AIController).get_current_order().get("type"), "move", "Soldat geht zum Abbauen hin")


func test_attack_markers_ring_ordered_target() -> void:
	var blue := _make_soldier(Teams.Team.BLUE, Vector3(-70, 0.1, 70))
	var red := _make_soldier(Teams.Team.RED, Vector3(-70, 0.1, 40), false)
	var ai := blue.ai_controller as AIController
	ai.attack(red)
	var markers := AttackMarkers.new()
	add_child_autofree(markers)
	markers.refresh()
	assert_true(red.status_markers.is_targeted(), "roter Kreis am Ziel")
	assert_false(blue.status_markers.is_targeted())
	ai.move_to(Vector3(-70, 0, 80))
	markers.refresh()
	assert_false(red.status_markers.is_targeted(), "neuer Befehl: Kreis weg")


func test_tank_fires_and_reloads() -> void:
	var tank: Tank = TankScene.instantiate()
	tank.position = Vector3(-70, 0.2, -70)
	add_child_autofree(tank)
	tank.ai_controller.deactivate()
	await wait_physics_frames(2)
	watch_signals(tank.weapon)
	tank.wants_fire = true
	await wait_physics_frames(3)
	assert_signal_emitted(tank.weapon, "fired", "Kanone feuert über den Intent")
	assert_true(tank.weapon.state.is_reloading(), "lädt danach nach")
	assert_gt(WeaponComponent.explosion_radius(tank.weapon.data), 0.5, "Einschlag ist als Explosion sichtbar")
