extends GutTest
## Tests für die Kampf-KI mit echten Soldaten auf einem Boden (AP 1.12).

const SoldierScene := preload("res://src/units/soldier/soldier.tscn")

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


func _make_soldier(team: Teams.Team, pos: Vector3, facing: Vector3 = Vector3.FORWARD) -> Unit:
	var soldier: Unit = SoldierScene.instantiate()
	soldier.team = team
	# Schnell und genau, damit der Test kurz bleibt.
	var data: UnitData = soldier.data.duplicate()
	data.reaction_time = 0.0
	data.aim_error_degrees = 0.0
	soldier.data = data
	soldier.transform = Transform3D(Basis.looking_at(facing, Vector3.UP), pos)
	add_child_autofree(soldier)
	return soldier


func _wall(pos: Vector3, size: Vector3) -> void:
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	wall.add_child(shape)
	wall.position = pos
	add_child_autofree(wall)


func test_starts_idle_without_enemies() -> void:
	var blue := _make_soldier(Teams.Team.BLUE, Vector3.ZERO)
	await wait_physics_frames(20)
	var ai := blue.ai_controller as AIController
	assert_eq(ai.state, AIController.State.IDLE)
	assert_null(ai.target)


func test_attacks_visible_enemy_in_range() -> void:
	var blue := _make_soldier(Teams.Team.BLUE, Vector3.ZERO)
	var red := _make_soldier(Teams.Team.RED, Vector3(0, 0, -20), Vector3.BACK)
	var ai := blue.ai_controller as AIController
	await wait_physics_frames(20)
	assert_eq(ai.state, AIController.State.ATTACK)
	if is_instance_valid(red):
		assert_true(ai.target == red or red.health.current_health < 100.0)


func test_firefight_ends_with_one_side_dead() -> void:
	var blue := _make_soldier(Teams.Team.BLUE, Vector3.ZERO)
	var red := _make_soldier(Teams.Team.RED, Vector3(0, 0, -20), Vector3.BACK)
	# Nur das Array einfangen: freigegebene Einheiten direkt im Lambda erzeugen Engine-Fehler.
	var fighters: Array = [blue, red]
	var one_dead := func() -> bool:
		return not is_instance_valid(fighters[0]) or not is_instance_valid(fighters[1])
	await wait_until(one_dead, 10.0)
	assert_true(one_dead.call(), "einer muss gefallen sein")


func test_ignores_enemy_out_of_sight_range() -> void:
	var blue := _make_soldier(Teams.Team.BLUE, Vector3.ZERO)
	var red := _make_soldier(Teams.Team.RED, Vector3(0, 0, -90), Vector3.BACK)
	await wait_physics_frames(20)
	assert_eq((blue.ai_controller as AIController).state, AIController.State.IDLE)
	assert_eq(red.health.current_health, 100.0)


func test_wall_blocks_line_of_sight() -> void:
	_wall(Vector3(0, 2, -10), Vector3(10, 4, 1))
	var blue := _make_soldier(Teams.Team.BLUE, Vector3.ZERO)
	var red := _make_soldier(Teams.Team.RED, Vector3(0, 0, -20), Vector3.BACK)
	await wait_physics_frames(20)
	var ai := blue.ai_controller as AIController
	assert_false(ai.has_line_of_sight(red))
	assert_eq(ai.state, AIController.State.IDLE)


func test_friendly_units_are_not_targeted() -> void:
	var a := _make_soldier(Teams.Team.BLUE, Vector3.ZERO)
	var b := _make_soldier(Teams.Team.BLUE, Vector3(0, 0, -10), Vector3.BACK)
	await wait_physics_frames(20)
	assert_null((a.ai_controller as AIController).target)
	assert_eq(b.health.current_health, 100.0)


func test_attack_pauses_move_order_and_resumes() -> void:
	var blue := _make_soldier(Teams.Team.BLUE, Vector3.ZERO)
	var ai := blue.ai_controller as AIController
	ai.move_to(Vector3(30, 0, 0))
	var red := _make_soldier(Teams.Team.RED, Vector3(0, 0, -20), Vector3.BACK)
	await wait_physics_frames(15)
	assert_eq(ai.state, AIController.State.ATTACK)
	assert_eq(blue.move_direction, Vector3.ZERO, "beim Angriff stehen bleiben")
	red.take_damage(1000.0)
	await wait_physics_frames(20)
	assert_eq(ai.state, AIController.State.MOVE, "nach dem Kampf Befehl fortsetzen")


func test_possessed_unit_does_not_auto_fire() -> void:
	var blue := _make_soldier(Teams.Team.BLUE, Vector3.ZERO)
	var ai := blue.ai_controller as AIController
	ai.deactivate()
	var _red := _make_soldier(Teams.Team.RED, Vector3(0, 0, -20), Vector3.BACK)
	await wait_physics_frames(20)
	assert_eq(ai.state, AIController.State.IDLE)
	assert_false(blue.wants_fire)
