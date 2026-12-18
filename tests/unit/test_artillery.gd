extends GutTest
## Tests für AP 3.3: Abschusswinkel, Artillerie und Feuer auf Position.

const ArtilleryScene := preload("res://src/units/artillery/artillery.tscn")
const ArtilleryData := preload("res://src/data/units/artillery.tres")
const Howitzer := preload("res://src/data/weapons/howitzer.tres")
const FactoryScene := preload("res://src/buildings/factory/factory.tscn")
const UnitScene := preload("res://src/units/unit.tscn")


func test_high_and_low_arc_reach_same_distance() -> void:
	var speed := 40.0
	var g := 9.8
	var distance := 120.0
	var high := Ballistics.launch_pitch(distance, 0.0, speed, g, true)
	var low := Ballistics.launch_pitch(distance, 0.0, speed, g, false)
	assert_gt(high, low)
	assert_almost_eq(high + low, PI / 2.0, 0.001, "Auf ebenem Boden ergänzen sich die Winkel zu 90°")
	for pitch: float in [high, low]:
		assert_almost_eq(_flat_range(pitch, speed, g), distance, 0.5)


func test_launch_pitch_with_height_difference() -> void:
	var pitch := Ballistics.launch_pitch(100.0, 10.0, 40.0, 9.8, false)
	var velocity := Vector3(0, sin(pitch), -cos(pitch)) * 40.0
	var time := 100.0 / -velocity.z
	var arrive := Ballistics.position_at(Vector3.ZERO, velocity, 9.8, time)
	assert_almost_eq(arrive.y, 10.0, 0.05)


func test_out_of_reach_is_nan() -> void:
	assert_true(is_nan(Ballistics.launch_pitch(500.0, 0.0, 40.0, 9.8)))
	assert_almost_eq(Ballistics.max_flat_range(40.0, 9.8), 1600.0 / 9.8, 0.01)


func test_firing_pitch_prefers_high_arc_within_limit() -> void:
	var limit := deg_to_rad(75.0)
	var far := Ballistics.firing_pitch(140.0, 0.0, 40.0, 9.8, limit)
	assert_gt(far, deg_to_rad(45.0), "Steilfeuer auf große Entfernung")
	var near := Ballistics.firing_pitch(40.0, 0.0, 40.0, 9.8, limit)
	assert_lt(near, deg_to_rad(45.0), "Zu steil für das Rohr: flache Bahn")


func test_howitzer_data() -> void:
	assert_true(Howitzer.indirect)
	assert_gt(Howitzer.min_range, 0.0)
	assert_lt(Howitzer.max_range, Ballistics.max_flat_range(Howitzer.projectile_speed, Ballistics.GRAVITY),
		"Höchstreichweite ist mit der Geschossgeschwindigkeit erreichbar")
	assert_gt(Howitzer.splash_radius, 0.0)


func test_factory_offers_artillery() -> void:
	var factory: Building = FactoryScene.instantiate()
	add_child_autofree(factory)
	assert_true(factory.get_production().options.has(ArtilleryData))


func test_artillery_camera_does_not_tilt_with_barrel() -> void:
	var artillery := _make_artillery(Vector3(200, 0.2, 200))
	await wait_physics_frames(2)
	var camera := artillery.get_first_person_camera()
	assert_not_null(camera)
	var before := camera.global_basis
	artillery.aim_pitch = deg_to_rad(60.0)
	await wait_physics_frames(3)
	assert_gt(artillery.head.rotation.x, deg_to_rad(50.0), "Rohr hebt sich")
	assert_true(camera.global_basis.is_equal_approx(before), "Kamera kippt nicht mit")


func test_fire_at_order_aims_with_arc_and_fires() -> void:
	var artillery := _make_artillery(Vector3(-200, 0.2, 200))
	await wait_physics_frames(2)
	var ai := artillery.ai_controller as AIController
	assert_true(ai.has_indirect_weapon())
	var point := artillery.global_position + Vector3(0, 0, -80)
	ai.fire_at(point, 1)
	watch_signals(artillery.weapon)
	await wait_seconds(1.5)
	assert_gt(artillery.head.rotation.x, deg_to_rad(10.0), "Rohr steht im Bogen (80 m: flache Bahn um 13°)")
	assert_signal_emitted(artillery.weapon, "fired")
	assert_true(ai.is_idle(), "Befehl nach einem Schuss erledigt")


func test_fire_at_out_of_range_drives_closer() -> void:
	var artillery := _make_artillery(Vector3(-300, 0.2, -300))
	await wait_physics_frames(2)
	var ai := artillery.ai_controller as AIController
	ai.fire_at(artillery.global_position + Vector3(0, 0, -400))
	await wait_physics_frames(3)
	assert_gt(artillery.move_direction.length(), 0.5, "Fährt in Reichweite")
	assert_false(artillery.wants_fire)


func test_order_fire_at_only_reaches_indirect_units() -> void:
	var orders := CommandOrders.new()
	add_child_autofree(orders)
	var artillery := _make_artillery(Vector3(300, 0.2, -300))
	var rifleman: Unit = load("res://src/units/soldier/soldier.tscn").instantiate()
	rifleman.position = Vector3(310, 0.1, -300)
	add_child_autofree(rifleman)
	await wait_physics_frames(1)
	var count := orders.order_fire_at([artillery, rifleman], Vector3(300, 0, -420))
	assert_eq(count, 1)
	assert_eq((artillery.ai_controller as AIController).get_current_order().get("type"), "fire_at")
	assert_true((rifleman.ai_controller as AIController).is_idle())


func _make_artillery(pos: Vector3) -> Artillery:
	var artillery: Artillery = ArtilleryScene.instantiate()
	artillery.team = Teams.Team.BLUE
	artillery.position = pos
	add_child_autofree(artillery)
	_add_floor(pos)
	return artillery


func _add_floor(pos: Vector3) -> void:
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60, 1, 60)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(pos.x, -0.5, pos.z)
	add_child_autofree(floor_body)


func _flat_range(pitch: float, speed: float, g: float) -> float:
	return speed * speed * sin(2.0 * pitch) / g
