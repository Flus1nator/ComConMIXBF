extends GutTest
## Einheiten steigen über niedrige Kanten (Unit.move_with_step), aber nicht über Wände.

const SoldierScene := preload("res://src/units/soldier/soldier.tscn")
const TankScene := preload("res://src/units/tank/tank.tscn")


func _make_world(step_height: float) -> Node3D:
	var world := Node3D.new()
	add_child_autofree(world)
	world.add_child(_box(Vector3(100, 1, 100), Vector3(0, -0.5, 0)))
	world.add_child(_box(Vector3(20, step_height, 10), Vector3(0, step_height * 0.5, -12)))
	return world


func _box(size: Vector3, at: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	return body


func _drive(scene: PackedScene, world: Node3D, frames: int) -> Unit:
	var unit := scene.instantiate() as Unit
	unit.position = Vector3(0, 0.1, 0)
	world.add_child(unit)
	unit.ai_controller.deactivate()
	for _i in frames:
		unit.move_direction = Vector3.FORWARD
		await get_tree().physics_frame
	return unit


func test_ledge_detection() -> void:
	assert_true(StepMath.is_ledge(Vector3(0, 0, 1)))
	assert_true(StepMath.is_ledge(Vector3(0, 0.3, 1)))
	assert_false(StepMath.is_ledge(Vector3(0, 1, 0.2)), "Hang, keine Kante")
	assert_false(StepMath.is_ledge(Vector3.ZERO))


func test_soldier_climbs_low_ledge() -> void:
	var world := _make_world(0.4)
	var soldier := await _drive(SoldierScene, world, 150)
	assert_lt(soldier.global_position.z, -8.0, "Soldat ist über die Kante gestiegen")
	assert_gt(soldier.global_position.y, 0.3)


func test_tank_climbs_low_ledge() -> void:
	var world := _make_world(0.4)
	var tank := await _drive(TankScene, world, 150)
	assert_lt(tank.global_position.z, -8.0, "Panzer ist über die Kante gefahren")


func test_soldier_stops_at_wall() -> void:
	var world := _make_world(1.2)
	var soldier := await _drive(SoldierScene, world, 150)
	assert_gt(soldier.global_position.z, -7.5, "Wand bleibt eine Wand")
	assert_lt(soldier.global_position.y, 0.3)
