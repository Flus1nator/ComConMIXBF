extends GutTest
## Tests für Bauregeln und Bauablauf von Gebäuden.

const BarracksScene := preload("res://src/buildings/barracks/barracks.tscn")
const BarracksData := preload("res://src/data/buildings/barracks.tres")
const HqData := preload("res://src/data/buildings/hq.tres")


func test_snap_to_grid() -> void:
	assert_eq(PlacementRules.snap(Vector3(3.1, 0.2, -4.9)), Vector3(4, 0.2, -4))


func test_in_bounds() -> void:
	assert_true(PlacementRules.in_bounds(Vector3(0, 0, 90), Vector3(10, 4, 8)))
	assert_false(PlacementRules.in_bounds(Vector3(0, 0, 96), Vector3(10, 4, 8)))
	assert_false(PlacementRules.in_bounds(Vector3(-95, 0, 0), Vector3(10, 4, 8)))


func test_near_own_base() -> void:
	var own: Array[Vector3] = [Vector3(0, 0, 90)]
	assert_true(PlacementRules.near_own_base(Vector3(30, 0, 90), own, 40.0))
	assert_false(PlacementRules.near_own_base(Vector3(0, 0, 0), own, 40.0))
	assert_false(PlacementRules.near_own_base(Vector3(0, 0, 0), [] as Array[Vector3], 40.0))


func test_problem_text_order() -> void:
	var own: Array[Vector3] = [Vector3(0, 0, 90)]
	var size := Vector3(10, 4, 8)
	assert_eq(PlacementRules.problem(Vector3(20, 0, 80), size, own, 40.0, false, true), "")
	assert_eq(PlacementRules.problem(Vector3(20, 0, 80), size, own, 40.0, false, false), "Nicht genug Geld")
	assert_eq(PlacementRules.problem(Vector3(0, 4, 0), size, own, 40.0, false, true), "Nur auf ebenem Boden")
	assert_eq(PlacementRules.problem(Vector3(0, 0, 0), size, own, 40.0, false, true), "Zu weit von der eigenen Basis")
	assert_eq(PlacementRules.problem(Vector3(20, 0, 80), size, own, 40.0, true, true), "Platz ist belegt")


func test_hq_can_build_barracks() -> void:
	assert_true(HqData.build_options.has(BarracksData))
	assert_false(BarracksData.scene_path.is_empty())


func test_construction_blocks_production_until_done() -> void:
	var barracks: Building = BarracksScene.instantiate()
	add_child_autofree(barracks)
	barracks.set_physics_process(false)
	barracks.start_construction()
	assert_false(barracks.is_complete())
	assert_false(barracks.is_producer(), "Baustelle zählt nicht als Produktion")
	assert_almost_eq(barracks.health.current_health, barracks.health.max_health * 0.1, 0.01)
	var production := barracks.get_production()
	production.account = TeamEconomy.new(preload("res://src/data/economy/default_economy.tres"))
	assert_false(production.order_unit(production.options[0]), "Baustelle darf nicht produzieren")
	watch_signals(barracks)
	barracks.advance_construction(BarracksData.build_time * 0.5)
	assert_almost_eq(barracks.construction_ratio(), 0.5, 0.01)
	barracks.advance_construction(BarracksData.build_time)
	assert_true(barracks.is_complete())
	assert_signal_emitted(barracks, "construction_finished")
	assert_almost_eq(barracks.health.current_health, barracks.health.max_health, 0.5)
	assert_true(production.order_unit(production.options[0]))


func test_building_may_not_block_an_exit() -> void:
	var exits: Array[Vector3] = [Vector3(-20, 0, 84), Vector3(-20, 0, 78)]
	assert_true(PlacementRules.blocks_exit(Vector3(-20, 0, 74), Vector3(10, 4, 7), exits), "direkt vor dem Tor")
	assert_true(PlacementRules.blocks_exit(Vector3(-14, 0, 80), Vector3(12, 2, 4), exits), "Rand reicht ans Tor")
	assert_false(PlacementRules.blocks_exit(Vector3(10, 0, 80), Vector3(10, 4, 7), exits), "daneben ist frei")
	assert_false(PlacementRules.blocks_exit(Vector3(-20, 0, 74), Vector3(10, 4, 7), [] as Array[Vector3]))
