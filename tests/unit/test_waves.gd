extends GutTest
## Tests für Angriffswellen, Verteidigung, Gebäudeangriff und Schwierigkeit (AP 2.10).

const MainScene := preload("res://src/main/main.tscn")
const SoldierScene := preload("res://src/units/soldier/soldier.tscn")
const HqScene := preload("res://src/buildings/hq/hq.tscn")


func test_wave_size_grows_and_depends_on_difficulty() -> void:
	var normal := MatchSettings.Difficulty.NORMAL
	assert_eq(WavePlan.wave_size(0.0, normal), 4)
	assert_gt(WavePlan.wave_size(600.0, normal), WavePlan.wave_size(0.0, normal))
	assert_lt(WavePlan.wave_size(0.0, MatchSettings.Difficulty.EASY), WavePlan.wave_size(0.0, MatchSettings.Difficulty.HARD))
	assert_eq(WavePlan.wave_size(100000.0, MatchSettings.Difficulty.HARD), WavePlan.MAX_WAVE)


func test_nearest_point_and_threat() -> void:
	var base := Vector3(0, 0, -93)
	var points: Array[Vector3] = [Vector3(55, 0, -5), Vector3(-6, 4, 6), Vector3(-55, 0, 5)]
	assert_eq(WavePlan.nearest_point(base, points), Vector3(-6, 4, 6), "Hügel liegt dem roten HQ am nächsten")
	assert_null(WavePlan.nearest_point(base, [] as Array[Vector3]))
	var bases: Array[Vector3] = [base]
	assert_null(WavePlan.threat_near_base([Vector3(0, 0, 0)] as Array[Vector3], bases))
	assert_eq(WavePlan.threat_near_base([Vector3(0, 0, 0), Vector3(10, 0, -70)] as Array[Vector3], bases),
		Vector3(10, 0, -70))


func test_difficulty_settings() -> void:
	assert_lt(MatchSettings.ai_income_multiplier(MatchSettings.Difficulty.EASY), 1.0)
	assert_gt(MatchSettings.ai_income_multiplier(MatchSettings.Difficulty.HARD), 1.0)
	var account := TeamEconomy.new(preload("res://src/data/economy/default_economy.tres"))
	var normal_income := account.income_per_second(1)
	account.income_multiplier = 2.0
	assert_almost_eq(account.income_per_second(1), normal_income * 2.0, 0.001)


func test_soldier_attacks_building() -> void:
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	shape.shape = box
	shape.position.y = -0.5
	floor_body.add_child(shape)
	add_child_autofree(floor_body)
	var hq: Building = HqScene.instantiate()
	hq.team = Teams.Team.RED
	add_child_autofree(hq)
	var soldier: Unit = SoldierScene.instantiate()
	soldier.team = Teams.Team.BLUE
	soldier.position = Vector3(0, 0.1, 25)
	add_child_autofree(soldier)
	var ai := soldier.ai_controller as AIController
	ai.attack_building(hq)
	await wait_physics_frames(180)
	assert_lt(hq.health.current_health, hq.health.max_health, "HQ nimmt Schaden")
	assert_eq(ai.state, AIController.State.MOVE, "Gebäudeangriff läuft als Befehl")


func test_commander_launches_wave() -> void:
	var main: Node3D = MainScene.instantiate()
	add_child(main)
	var commander: CommanderAI = main.commander
	commander.enabled = false
	commander.units_per_point = 0
	await wait_physics_frames(2)
	main.economy.get_team(Teams.Team.RED).money = 0.0
	commander.think()
	assert_eq(commander.waves_launched, 1)
	var mobile: Array = main.get_team_units(Teams.Team.RED).filter(func(u: Unit) -> bool: return not u.is_structure())
	assert_eq(commander.wave.size(), mobile.size(), "alle freien Einheiten in der Welle, Türme bleiben stehen")
	for unit in commander.wave:
		assert_false((unit.ai_controller as AIController).is_idle(), "Welle hat ein Ziel")
	main.free()


func test_commander_defends_base() -> void:
	var main: Node3D = MainScene.instantiate()
	add_child(main)
	var commander: CommanderAI = main.commander
	commander.enabled = false
	await wait_physics_frames(2)
	main.economy.get_team(Teams.Team.RED).money = 0.0
	var intruder: Unit = main.get_team_units(Teams.Team.BLUE)[0]
	intruder.global_position = Vector3(30, 0.1, -75)
	commander.think()
	assert_true(commander.defending)
	main.free()


func test_command_orders_attack_enemy_building() -> void:
	var main: Node3D = MainScene.instantiate()
	add_child(main)
	main.commander.enabled = false
	await wait_physics_frames(2)
	var red_hq: Building = main.get_node("TestMap").get_headquarters(Teams.Team.RED)
	var blue: Array = main.get_team_units(Teams.Team.BLUE).filter(func(u: Unit) -> bool: return not u.is_structure())
	assert_eq(main.orders.order_attack_building(blue, red_hq), blue.size())
	var order: Dictionary = (blue[0].ai_controller as AIController).get_current_order()
	assert_eq(order.get("type"), "attack_building")
	var blue_hq: Building = main.get_node("TestMap").get_headquarters(Teams.Team.BLUE)
	assert_eq(main.orders.order_attack_building(blue, blue_hq), 0, "Eigene Gebäude werden nicht angegriffen")
	main.free()
