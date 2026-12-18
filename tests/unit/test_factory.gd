extends GutTest
## Tests für die Fabrik: Bauvoraussetzung Kaserne, Panzerproduktion (AP 2.7).

const MainScene := preload("res://src/main/main.tscn")
const FactoryData := preload("res://src/data/buildings/factory.tres")
const BarracksData := preload("res://src/data/buildings/barracks.tres")
const HqData := preload("res://src/data/buildings/hq.tres")

var _main: Node3D


func before_all() -> void:
	_main = MainScene.instantiate()
	add_child(_main)


func after_all() -> void:
	ModeManager.release()
	_main.free()


func test_requirements_logic() -> void:
	assert_eq(BuildRequirements.missing(FactoryData, []), BarracksData)
	assert_null(BuildRequirements.missing(FactoryData, [BarracksData]))
	assert_eq(BuildRequirements.problem_text(FactoryData, []), "Benötigt: Kaserne")
	assert_eq(BuildRequirements.problem_text(BarracksData, []), "")


func test_hq_offers_factory() -> void:
	assert_true(HqData.build_options.has(FactoryData))


func test_start_barracks_fulfils_requirement() -> void:
	assert_true(_main.completed_building_types(Teams.Team.BLUE).has(BarracksData))
	_main.economy.get_team(Teams.Team.BLUE).supply = 2000.0
	assert_eq(_main.placer.check_placement(FactoryData, Vector3(34, 0, 84)), "")


func test_factory_builds_crewed_tank() -> void:
	var account: TeamEconomy = _main.economy.get_team(Teams.Team.BLUE)
	account.supply = 2000.0
	var factory: Building = _main.place_building(FactoryData, Teams.Team.BLUE,
		Transform3D(Basis.IDENTITY, Vector3(34, 0, 84)))
	assert_not_null(factory)
	assert_almost_eq(account.supply, 2000.0 - FactoryData.cost, 1.0)
	factory.advance_construction(FactoryData.build_time + 1.0)
	assert_true(factory.is_complete())
	var production := factory.get_production()
	assert_true(production.order_unit(production.options[0]))
	var spawn := production.get_spawn_transform()
	assert_gt(spawn.origin.distance_to(factory.global_position), FactoryData.size.z * 0.5 + 4.0,
		"Ausgang weit genug vor der Fabrik")
	var tank := _main.spawn_unit(production.options[0], Teams.Team.BLUE, spawn, production.get_rally_point()) as Tank
	assert_not_null(tank)
	assert_true(tank.has_crew)
	assert_true(tank.ai_controller.is_active())
