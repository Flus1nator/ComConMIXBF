extends GutTest
## Tests für die Soldaten-Szene und das KI-Controller-Grundgerüst.

const SoldierScene := preload("res://src/units/soldier/soldier.tscn")


func _make_soldier(team: Teams.Team = Teams.Team.BLUE) -> Unit:
	var soldier: Unit = SoldierScene.instantiate()
	soldier.team = team
	add_child_autofree(soldier)
	return soldier


func test_soldier_uses_soldier_data() -> void:
	var soldier := _make_soldier()
	assert_eq(soldier.data.display_name, "Soldat")
	assert_eq(soldier.health.max_health, soldier.data.max_health)


func test_soldier_has_navigation_agent() -> void:
	var soldier := _make_soldier()
	assert_not_null(soldier.get_node_or_null("NavigationAgent3D"))


func test_ai_controller_is_active_after_spawn() -> void:
	var soldier := _make_soldier()
	assert_true(soldier.ai_controller is AIController)
	assert_true(soldier.ai_controller.is_active())
	assert_eq(soldier.ai_controller.unit, soldier)


func test_idle_ai_keeps_unit_still() -> void:
	var soldier := _make_soldier()
	soldier.move_direction = Vector3.FORWARD
	soldier.ai_controller._physics_process(0.016)
	assert_eq(soldier.move_direction, Vector3.ZERO)
	assert_true((soldier.ai_controller as AIController).is_idle())


func test_orders_queue() -> void:
	var ai := _make_soldier().ai_controller as AIController
	watch_signals(ai)
	ai.set_order({"type": "move", "target": Vector3(1, 0, 1)})
	ai.queue_order({"type": "move", "target": Vector3(2, 0, 2)})
	assert_false(ai.is_idle())
	assert_eq(ai.get_current_order()["target"], Vector3(1, 0, 1))
	assert_signal_emit_count(ai, "order_started", 1)
	ai.set_order({"type": "move", "target": Vector3(5, 0, 5)})
	assert_eq(ai.get_current_order()["target"], Vector3(5, 0, 5))
	ai.clear_orders()
	assert_true(ai.is_idle())


func test_team_color_applied() -> void:
	var red := _make_soldier(Teams.Team.RED)
	var body := red.get_node("Body") as MeshInstance3D
	var material := body.material_override as StandardMaterial3D
	assert_not_null(material)
	assert_eq(material.albedo_color, Teams.model_tint(Teams.Team.RED))
