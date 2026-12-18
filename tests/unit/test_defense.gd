extends GutTest
## Tests für Verteidigungsbauwerke: Schützengraben, Geschützturm (stationäre, übernehmbare Einheiten)
## und Panzersperre (Gebäude).

const MainScene := preload("res://src/main/main.tscn")
const HqData := preload("res://src/data/buildings/hq.tres")
const TrenchData := preload("res://src/data/buildings/trench.tres")
const TurretData := preload("res://src/data/buildings/turret.tres")
const TankTrapData := preload("res://src/data/buildings/tank_trap.tres")
const TrenchUnit := preload("res://src/data/units/trench.tres")
const TurretUnit := preload("res://src/data/units/turret.tres")
const BarracksData := preload("res://src/data/buildings/barracks.tres")
const FactoryData := preload("res://src/data/buildings/factory.tres")
const SoldierScene := preload("res://src/units/soldier/soldier.tscn")
const TankScene := preload("res://src/units/tank/tank.tscn")

var _main: Node3D


func before_each() -> void:
	_main = MainScene.instantiate()
	add_child(_main)
	_main.commander.enabled = false
	_main.economy.get_team(Teams.Team.BLUE).money = 3000.0


func after_each() -> void:
	ModeManager.release()
	_main.free()


func test_hq_offers_defenses() -> void:
	for data: BuildingData in [TrenchData, TurretData, TankTrapData]:
		assert_true(HqData.build_options.has(data), data.display_name)
		assert_true(data.is_defense)
	assert_true(TrenchUnit.is_structure)
	assert_true(TurretUnit.is_structure)
	assert_eq(TrenchUnit.move_speed, 0.0)
	assert_eq(TurretUnit.move_speed, 0.0)
	assert_gt(TurretUnit.max_health, TrenchUnit.max_health, "Turm hält mehr aus als Graben")
	assert_eq(TrenchUnit.metal_cost, 0, "Bauwerke kosten nur Geld")


func test_turret_is_built_as_structure_and_can_be_possessed() -> void:
	var placed: Node3D = _main.place_building(TurretData, Teams.Team.BLUE,
		Transform3D(Basis.IDENTITY, Vector3(34, 0, 80)))
	assert_true(placed is DefenseStructure, "Turm ist eine stationäre Einheit")
	var turret := placed as DefenseStructure
	assert_almost_eq(_main.economy.get_team(Teams.Team.BLUE).money, 3000.0 - TurretData.cost, 0.5)
	assert_true(_main.get_team_units(Teams.Team.BLUE).has(turret))
	assert_false(turret.is_complete())
	assert_false(turret.can_be_possessed(), "im Bau nicht übernehmbar")
	turret.advance_construction(TurretData.build_time + 1.0)
	assert_true(turret.is_complete())
	assert_almost_eq(turret.health.current_health, turret.health.max_health, 1.0)
	assert_true(ModeManager.possess(turret, false))
	assert_eq(ModeManager.possessed_unit, turret)
	ModeManager.release()


func test_structure_ignores_move_orders_and_stays() -> void:
	var trench := _main.place_building(TrenchData, Teams.Team.BLUE,
		Transform3D(Basis.IDENTITY, Vector3(-30, 0, 80))) as DefenseStructure
	assert_not_null(trench)
	trench.advance_construction(TrenchData.build_time + 1.0)
	var start := trench.global_position
	assert_eq(_main.orders.order_move([trench], Vector3(0, 0, 0)).size(), 0, "kein Marschbefehl")
	trench.move_direction = Vector3.FORWARD
	await wait_physics_frames(20)
	assert_almost_eq(Vector2(trench.global_position.x, trench.global_position.z), Vector2(start.x, start.z), Vector2(0.05, 0.05))


func test_structure_turns_head_not_body() -> void:
	var turret := _main.place_building(TurretData, Teams.Team.BLUE,
		Transform3D(Basis.IDENTITY, Vector3(34, 0, 80))) as DefenseStructure
	turret.advance_construction(TurretData.build_time + 1.0)
	var body_yaw := turret.rotation.y
	turret.look_direction = Vector3.RIGHT
	await wait_physics_frames(60)
	assert_almost_eq(turret.rotation.y, body_yaw, 0.001, "Sockel dreht nicht")
	assert_ne(turret.head.rotation.y, 0.0, "Turm dreht")


func test_tank_trap_is_a_building() -> void:
	var placed: Node3D = _main.place_building(TankTrapData, Teams.Team.BLUE,
		Transform3D(Basis.IDENTITY, Vector3(-34, 0, 70)))
	assert_true(placed is Building)
	assert_eq((placed as Building).data, TankTrapData)


func test_defenses_may_be_built_at_held_supply_points() -> void:
	var points: Array = _main.get_node("TestMap").get_supply_points()
	var point: SupplyPoint = points[0]
	point.owner_team = Teams.Team.BLUE
	var anchors := BuildingPlacer.anchor_positions(get_tree(), Teams.Team.BLUE, TurretData)
	assert_true(anchors.has(point.global_position), "gehaltener Punkt zählt für Verteidigung")
	anchors = BuildingPlacer.anchor_positions(get_tree(), Teams.Team.BLUE, BarracksData)
	assert_false(anchors.has(point.global_position), "aber nicht für normale Gebäude")


func test_commander_leaves_structures_alone() -> void:
	var trench := _main.place_building(TrenchData, Teams.Team.RED,
		Transform3D(Basis.IDENTITY, Vector3(30, 0, -80))) as DefenseStructure
	assert_not_null(trench)
	trench.advance_construction(TrenchData.build_time + 1.0)
	assert_false(_main.commander._is_free_to_command(trench))


func test_structures_cannot_board_tanks() -> void:
	var trench := _main.place_building(TrenchData, Teams.Team.BLUE,
		Transform3D(Basis.IDENTITY, Vector3(-30, 0, 80))) as DefenseStructure
	var tank: Tank = TankScene.instantiate()
	tank.has_crew = false
	tank.position = Vector3(-24, 0.2, 80)
	_main.get_node("Units").add_child(tank)
	assert_false(tank.can_board(trench))


func test_plan_builds_defense_late() -> void:
	var catalog := {"barracks": BarracksData, "factory": FactoryData, "defense": TurretData}
	var state := {"money": TurretData.cost + CommanderPlan.DEFENSE_RESERVE, "army": 8, "barracks": 2,
		"barracks_complete": 2, "factories": 1, "factories_complete": 1, "airfields": 1, "defenses": 0,
		"producers": []}
	var actions := CommanderPlan.decide(state, catalog)
	assert_eq(actions.size(), 1)
	assert_eq(actions[0]["building"], TurretData)
	state["defenses"] = CommanderPlan.MAX_DEFENSES
	assert_eq(CommanderPlan.decide(state, catalog).size(), 0, "nicht mehr als MAX_DEFENSES")


func test_tank_trap_only_takes_explosive_damage() -> void:
	var rifle: WeaponData = load("res://src/data/weapons/rifle.tres")
	var sniper: WeaponData = load("res://src/data/weapons/sniper_rifle.tres")
	var cannon: WeaponData = load("res://src/data/weapons/cannon.tres")
	var howitzer: WeaponData = load("res://src/data/weapons/howitzer.tres")
	assert_true(TankTrapData.explosive_only)
	assert_eq(WeaponComponent.building_factor(rifle, TankTrapData), 0.0, "Gewehr prallt ab")
	assert_eq(BalanceMath.time_to_destroy(sniper, TankTrapData), INF)
	assert_gt(WeaponComponent.building_factor(cannon, TankTrapData), 0.0)
	assert_gt(WeaponComponent.building_factor(rifle, BarracksData), 0.0, "normale Gebäude unverändert")
	# Abbau dauert etwa so lange wie Sprengen (±25 %).
	var blast := minf(BalanceMath.time_to_destroy(cannon, TankTrapData), BalanceMath.time_to_destroy(howitzer, TankTrapData))
	assert_between(TankTrapData.dismantle_time, blast * 0.75, blast * 1.25)


func test_dismantle_damage_math() -> void:
	assert_almost_eq(Building.dismantle_damage(1500.0, 15.0, 1, 1.0), 100.0, 0.001)
	assert_almost_eq(Building.dismantle_damage(1500.0, 15.0, 2, 1.0), 200.0, 0.001, "zwei Soldaten doppelt so schnell")
	assert_almost_eq(Building.dismantle_damage(1500.0, 15.0, 10, 1.0), 100.0 * Building.MAX_DISMANTLERS, 0.001)
	assert_eq(Building.dismantle_damage(1500.0, 0.0, 3, 1.0), 0.0, "nicht abbaubar")
	assert_eq(Building.dismantle_damage(1500.0, 15.0, 0, 1.0), 0.0)


func test_enemy_soldiers_dismantle_tank_trap() -> void:
	var trap := _main.place_building(TankTrapData, Teams.Team.BLUE,
		Transform3D(Basis.IDENTITY, Vector3(-34, 0, 60))) as Building
	trap.advance_construction(TankTrapData.build_time + 1.0)
	var friend: Unit = SoldierScene.instantiate()
	friend.team = Teams.Team.BLUE
	friend.position = Vector3(-34, 0.1, 58.5)
	_main.get_node("Units").add_child(friend)
	assert_eq(trap.count_dismantlers(), 0, "eigene Soldaten bauen nicht ab")
	var enemy: Unit = SoldierScene.instantiate()
	enemy.team = Teams.Team.RED
	enemy.position = Vector3(-34, 0.1, 61.5)
	_main.get_node("Units").add_child(enemy)
	assert_eq(trap.count_dismantlers(), 1)
	var before := trap.health.current_health
	trap.dismantle(1.0, 1)
	assert_almost_eq(before - trap.health.current_health, trap.health.max_health / TankTrapData.dismantle_time, 0.01)
