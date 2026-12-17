extends GutTest
## Integrationstest: Bewegungsbefehle auf der Testkarte (echte Navigation und Physik).

const TestMapScene := preload("res://src/maps/test_map/test_map.tscn")
const SoldierScene := preload("res://src/units/soldier/soldier.tscn")

var _map: TestMap
var _orders: CommandOrders


func before_all() -> void:
	_map = TestMapScene.instantiate()
	add_child(_map)
	_orders = CommandOrders.new()
	add_child(_orders)


func after_all() -> void:
	_orders.free()
	_map.free()


func _spawn(pos: Vector3) -> Unit:
	var soldier: Unit = SoldierScene.instantiate()
	add_child_autofree(soldier)
	soldier.global_position = pos + Vector3.UP * 0.1
	return soldier


func _await_navigation() -> void:
	var nav_map := _map.navigation_region.get_navigation_map()
	for _i in 120:
		if NavigationServer3D.map_get_iteration_id(nav_map) > 0:
			return
		await wait_physics_frames(1)


func test_order_move_gives_each_unit_its_own_target() -> void:
	var units := [_spawn(Vector3(-2, 0, 80)), _spawn(Vector3(0, 0, 80)), _spawn(Vector3(2, 0, 80))]
	var targets := _orders.order_move(units, Vector3(0, 0, 40))
	assert_eq(targets.size(), 3)
	for u in units:
		var ai := (u as Unit).ai_controller as AIController
		assert_false(ai.is_idle())
		assert_eq(ai.get_current_order()["type"], "move")
	assert_ne(targets[0], targets[1])


func test_queued_order_is_appended() -> void:
	var unit := _spawn(Vector3(10, 0, 80))
	var ai := unit.ai_controller as AIController
	_orders.order_move([unit], Vector3(10, 0, 60))
	_orders.order_move([unit], Vector3(10, 0, 50), true)
	assert_eq(ai.get_current_order()["target"], Vector3(10, 0, 60))
	ai.clear_orders()


func test_soldier_walks_to_target_around_bunker() -> void:
	await _await_navigation()
	# Start südlich des blauen Bunkers (z=62), Ziel nördlich davon: Weg führt außen herum.
	var unit := _spawn(Vector3(0, 0, 70))
	var ai := unit.ai_controller as AIController
	var target := Vector3(0, 0, 54)
	watch_signals(ai)
	ai.move_to(target)
	await wait_until(func(): return ai.is_idle(), 15.0)
	assert_true(ai.is_idle(), "Ziel nicht rechtzeitig erreicht, Position: %s" % unit.global_position)
	var flat := Vector2(unit.global_position.x - target.x, unit.global_position.z - target.z)
	assert_lt(flat.length(), 1.5)
	assert_signal_emitted(ai, "order_completed")
	assert_eq(unit.move_direction, Vector3.ZERO, "Einheit steht nach Ankunft still")
