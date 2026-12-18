extends GutTest
## Tests für AP 3.4 (Flugfeld) und AP 3.5 (Hubschrauber).

const HeliScene := preload("res://src/units/helicopter/helicopter.tscn")
const HeliData := preload("res://src/data/units/helicopter.tres")
const AirfieldData := preload("res://src/data/buildings/airfield.tres")
const AirfieldScene := preload("res://src/buildings/airfield/airfield.tscn")
const FactoryData := preload("res://src/data/buildings/factory.tres")
const HqData := preload("res://src/data/buildings/hq.tres")


func test_horizontal_velocity_accelerates_in_air_only() -> void:
	var in_air := HeliMath.horizontal_velocity(Vector3.ZERO, Vector3.FORWARD, 20.0, 10.0, 15.0, 0.5)
	assert_almost_eq(in_air.z, -5.0, 0.001)
	var grounded := HeliMath.horizontal_velocity(Vector3.ZERO, Vector3.FORWARD, 20.0, 10.0, 0.0, 0.5)
	assert_eq(grounded, Vector3.ZERO, "Am Boden erst abheben")


func test_vertical_speed_respects_max_altitude() -> void:
	assert_almost_eq(HeliMath.vertical_speed(0.0, 1.0, 6.0, 10.0, 60.0, 10.0, 0.1), 1.0, 0.001)
	assert_almost_eq(HeliMath.vertical_speed(3.0, 1.0, 6.0, 61.0, 60.0, 10.0, 0.1), 2.0, 0.001,
		"Über der Höchstgrenze wird das Steigen abgebaut")
	assert_almost_eq(HeliMath.vertical_speed(0.0, -1.0, 6.0, 30.0, 60.0, 100.0, 1.0), -6.0, 0.001)


func test_hold_altitude_input() -> void:
	assert_eq(HeliMath.hold_altitude_input(0.0, 22.0), 1.0)
	assert_eq(HeliMath.hold_altitude_input(40.0, 22.0), -1.0)
	assert_almost_eq(HeliMath.hold_altitude_input(21.0, 22.0), 0.25, 0.001)


func test_tilt_leans_into_flight_direction() -> void:
	var tilt := HeliMath.tilt(Vector3(0, 0, -20), 20.0, 0.2)
	assert_almost_eq(tilt.x, -0.2, 0.001, "Nase nach unten beim Vorwärtsflug")
	assert_almost_eq(tilt.y, 0.0, 0.001)


func test_vertical_axis_from_keys() -> void:
	assert_eq(PlayerController.vertical_axis(true, false), 1.0)
	assert_eq(PlayerController.vertical_axis(false, true), -1.0)
	assert_eq(PlayerController.vertical_axis(true, true), 0.0)


func test_helicopter_takes_off_and_flies() -> void:
	var heli := _make_heli(Vector3(400, 0.1, 400))
	heli.ai_controller.deactivate()
	await wait_physics_frames(2)
	assert_lt(heli.get_altitude(), 0.6, "Startet am Boden")
	heli.vertical_input = 1.0
	await wait_seconds(1.5)
	assert_gt(heli.get_altitude(), 4.0, "Steigt")
	heli.vertical_input = 0.0
	await wait_seconds(1.0)
	var start := heli.global_position
	heli.move_direction = Vector3.FORWARD
	await wait_seconds(1.0)
	assert_lt(heli.global_position.z, start.z - 3.0, "Fliegt vorwärts")
	assert_almost_eq(heli.global_position.y, start.y, 1.5, "Hält ohne Eingabe die Höhe")


func test_ai_climbs_to_cruise_altitude() -> void:
	var heli := _make_heli(Vector3(-400, 0.1, 400))
	await wait_seconds(4.0)
	assert_gt(heli.get_altitude(), 12.0)
	assert_lt(heli.get_altitude(), HeliData.max_altitude)


func test_helicopter_data() -> void:
	assert_true(HeliData.is_aircraft)
	assert_true(HeliData.is_vehicle)
	assert_lt(HeliData.cruise_altitude, HeliData.max_altitude)


func test_airfield_requires_factory_and_builds_helicopter() -> void:
	assert_true(AirfieldData.requires.has(FactoryData))
	assert_true(HqData.build_options.has(AirfieldData))
	assert_not_null(BuildRequirements.missing(AirfieldData, [] as Array[BuildingData]))
	var airfield: Building = AirfieldScene.instantiate()
	add_child_autofree(airfield)
	assert_true(airfield.get_production().options.has(HeliData))


func _make_heli(pos: Vector3) -> Helicopter:
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 1, 80)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(pos.x, -0.5, pos.z)
	add_child_autofree(floor_body)
	var heli: Helicopter = HeliScene.instantiate()
	heli.team = Teams.Team.BLUE
	heli.position = pos
	add_child_autofree(heli)
	return heli
