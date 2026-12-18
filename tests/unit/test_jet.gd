extends GutTest
## Tests für AP 3.6: Kampfjet (Flugmodell, Bodenschutz, Warteschleife, Angriffsanflug).

const JetScene := preload("res://src/units/jet/jet.tscn")
const JetData := preload("res://src/data/units/jet.tres")
const AirfieldScene := preload("res://src/buildings/airfield/airfield.tscn")
const UnitScene := preload("res://src/units/unit.tscn")


func test_throttle_keeps_speed_in_limits() -> void:
	assert_almost_eq(JetMath.throttle_speed(50.0, 0.0, 30.0, 70.0, 1000.0, 1.0), 50.0, 0.001, "Reise")
	assert_almost_eq(JetMath.throttle_speed(50.0, 1.0, 30.0, 70.0, 1000.0, 1.0), 70.0, 0.001, "Vollgas")
	assert_almost_eq(JetMath.throttle_speed(50.0, -1.0, 30.0, 70.0, 1000.0, 1.0), 30.0, 0.001, "Nie unter Mindest")
	assert_almost_eq(JetMath.throttle_speed(30.0, 1.0, 30.0, 70.0, 10.0, 0.5), 35.0, 0.001, "Beschleunigung begrenzt")


func test_safe_pitch_pulls_up_near_ground() -> void:
	var max_pitch := deg_to_rad(40.0)
	assert_gt(JetMath.safe_pitch(-0.5, 3.0, 8.0, 120.0, max_pitch), 0.0, "Zu tief: hochziehen")
	assert_gt(JetMath.safe_pitch(-0.5, 12.0, 8.0, 120.0, max_pitch), -0.5, "Sturzflug wird flacher")
	assert_almost_eq(JetMath.safe_pitch(-0.5, 60.0, 8.0, 120.0, max_pitch), -0.5, 0.001)
	assert_eq(JetMath.safe_pitch(0.4, 130.0, 8.0, 120.0, max_pitch), 0.0, "Über der Höchstgrenze nicht steigen")
	assert_almost_eq(JetMath.safe_pitch(2.0, 60.0, 8.0, 120.0, max_pitch), max_pitch, 0.001)


func test_velocity_points_along_heading() -> void:
	var v := JetMath.velocity(0.0, 0.0, 50.0)
	assert_almost_eq(v.z, -50.0, 0.001)
	var climb := JetMath.velocity(PI / 2.0, deg_to_rad(30.0), 50.0)
	assert_almost_eq(climb.y, 25.0, 0.01)
	assert_almost_eq(climb.x, -50.0 * cos(deg_to_rad(30.0)), 0.01, "Kurs 90° = nach -x")


func test_orbit_direction() -> void:
	var far := JetMath.orbit_direction(Vector3(300, 0, 0), Vector3.ZERO, 80.0)
	assert_lt(far.x, -0.9, "Weit weg: zum Mittelpunkt")
	var on_circle := JetMath.orbit_direction(Vector3(80, 0, 0), Vector3.ZERO, 80.0)
	assert_almost_eq(on_circle.x, 0.0, 0.01, "Auf dem Kreis: tangential")


func test_jet_data() -> void:
	assert_true(JetData.is_aircraft)
	assert_gt(JetData.min_speed, 0.0)
	assert_gt(JetData.move_speed, JetData.min_speed)


func test_airfield_builds_jet() -> void:
	var airfield: Building = AirfieldScene.instantiate()
	add_child_autofree(airfield)
	assert_true(airfield.get_production().options.has(JetData))


func test_jet_never_stops_and_takes_off() -> void:
	var jet := _make_jet(Vector3(600, 0.2, 600))
	jet.ai_controller.deactivate()
	await wait_physics_frames(2)
	var start := jet.global_position
	await wait_seconds(1.5)
	assert_gt(jet.speed, JetData.min_speed - 0.01)
	assert_gt(start.distance_to(jet.global_position), 30.0, "Fliegt ohne Eingabe weiter")
	assert_gt(jet.get_altitude(), 3.0, "Zieht vom Boden hoch")


func test_ai_jet_loiters_near_its_point() -> void:
	var jet := _make_jet(Vector3(-600, 40, 600))
	await wait_seconds(6.0)
	var offset := Vector2(jet.global_position.x + 600, jet.global_position.z - 600)
	assert_lt(offset.length(), 200.0, "Kreist in der Nähe, statt davonzufliegen")


func test_ai_jet_dives_on_ground_target() -> void:
	var jet := _make_jet(Vector3(600, 45, -600))
	var target := _make_ground_unit(Vector3(600, 0.1, -655))
	await wait_physics_frames(20)
	var ai := jet.ai_controller as AIController
	assert_eq(ai.target, target, "Bodenziel erfasst")
	assert_lt(jet.flight_pitch, 0.0, "Sturzflug auf das Ziel")


func _make_jet(pos: Vector3) -> Jet:
	_add_floor(pos)
	var jet: Jet = JetScene.instantiate()
	jet.team = Teams.Team.BLUE
	jet.position = pos
	add_child_autofree(jet)
	return jet


func _make_ground_unit(pos: Vector3) -> Unit:
	var unit: Unit = UnitScene.instantiate()
	unit.team = Teams.Team.RED
	unit.position = pos
	add_child_autofree(unit)
	return unit


func _add_floor(pos: Vector3) -> void:
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(600, 1, 600)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(pos.x, -0.5, pos.z)
	add_child_autofree(floor_body)
