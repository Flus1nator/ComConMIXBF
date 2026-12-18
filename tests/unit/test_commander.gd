extends GutTest
## Tests für den KI-Kommandanten (Wirtschaft, AP 2.9).

const MainScene := preload("res://src/main/main.tscn")
const BarracksData := preload("res://src/data/buildings/barracks.tres")
const FactoryData := preload("res://src/data/buildings/factory.tres")
const SoldierData := preload("res://src/data/units/soldier.tres")
const TankData := preload("res://src/data/units/tank.tres")

var _catalog := {"barracks": BarracksData, "factory": FactoryData}


func _state(money: float, army: int, barracks: int, complete: int, factories: int, producers: Array,
		metal: float = 1000.0) -> Dictionary:
	return {"money": money, "metal": metal, "army": army, "barracks": barracks, "barracks_complete": complete,
		"factories": factories, "producers": producers}


func _types(actions: Array) -> Array:
	return actions.map(func(a: Dictionary) -> String:
		return "%s:%s" % [a["type"], a["building"].display_name if a.has("building") else a["unit"].display_name])


func test_builds_barracks_first() -> void:
	var actions := CommanderPlan.decide(_state(400, 0, 0, 0, 0, []), _catalog)
	assert_eq(_types(actions), ["build:Kaserne"])


func test_builds_factory_when_affordable() -> void:
	var producers := [{"unit": SoldierData, "queue": 0, "ready": true}]
	var actions := CommanderPlan.decide(_state(650, 6, 1, 1, 0, producers), _catalog)
	assert_eq(_types(actions), ["build:Fabrik", "train:Soldat"])


func test_saves_for_factory_with_big_army() -> void:
	var producers := [{"unit": SoldierData, "queue": 0, "ready": true}]
	assert_eq(CommanderPlan.decide(_state(300, 6, 1, 1, 0, producers), _catalog), [] as Array[Dictionary])
	# Kleine Armee: trotzdem Soldaten.
	assert_eq(_types(CommanderPlan.decide(_state(300, 2, 1, 1, 0, producers), _catalog)), ["train:Soldat"])


func test_keeps_queues_short_and_skips_unready() -> void:
	var producers := [
		{"unit": SoldierData, "queue": 2, "ready": true},
		{"unit": TankData, "queue": 0, "ready": false},
	]
	assert_eq(CommanderPlan.decide(_state(5000, 10, 2, 2, 1, producers), _catalog), [] as Array[Dictionary])


func test_second_barracks_and_tank() -> void:
	var producers := [{"unit": TankData, "queue": 0, "ready": true}]
	var actions := CommanderPlan.decide(_state(1200, 8, 1, 1, 1, producers), _catalog)
	assert_eq(_types(actions), ["build:Kaserne", "train:Panzer"])


func test_no_vehicles_without_metal() -> void:
	var producers := [{"unit": TankData, "queue": 0, "ready": true}, {"unit": SoldierData, "queue": 0, "ready": true}]
	var actions := CommanderPlan.decide(_state(5000, 10, 2, 2, 1, producers, TankData.metal_cost - 1.0), _catalog)
	assert_eq(_types(actions), ["train:Soldat"], "ohne Metall nur Infanterie")
	# Metall für genau einen Panzer: zwei Fabriken bekommen nur einen Auftrag.
	producers = [{"unit": TankData, "queue": 0, "ready": true}, {"unit": TankData, "queue": 0, "ready": true}]
	actions = CommanderPlan.decide(_state(5000, 10, 2, 2, 1, producers, float(TankData.metal_cost)), _catalog)
	assert_eq(_types(actions), ["train:Panzer"])


func test_candidate_sites_lie_in_front_of_hq() -> void:
	var sites := CommanderPlan.candidate_sites(Vector3(0, 0, -93), Vector3.BACK)
	assert_gt(sites.size(), 10)
	for site in sites:
		assert_gt(site.z, -93.0, "vor dem HQ (Richtung +Z)")


func test_commander_builds_trains_and_captures() -> void:
	var main: Node3D = MainScene.instantiate()
	add_child(main)
	var commander: CommanderAI = main.commander
	commander.enabled = false
	await wait_physics_frames(2)
	var account: TeamEconomy = main.economy.get_team(Teams.Team.RED)
	account.money = 2000.0
	var buildings_before: int = main.get_team_buildings(Teams.Team.RED).size()
	commander.think()
	assert_eq(main.get_team_buildings(Teams.Team.RED).size(), buildings_before + 1, "Fabrik gebaut")
	assert_lt(account.money, 2000.0 - FactoryData.cost + 1.0)
	var barracks: Building = main.get_team_buildings(Teams.Team.RED).filter(
		func(b: Building) -> bool: return b.data == BarracksData)[0]
	assert_gt(barracks.get_production().queue.items.size(), 0, "Kaserne produziert")
	assert_gt(commander.assignments.size(), 0, "Einheiten zu Nachschubpunkten geschickt")
	var unit: Unit = commander.assignments.keys()[0]
	assert_false((unit.ai_controller as AIController).is_idle())
	main.free()
