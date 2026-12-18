extends GutTest
## Tests für Schadensstufen, Wracks, Fahrstaub und Nachbrenner (Phase 4, Block Q).

const UnitScene := preload("res://src/units/unit.tscn")
const TankScene := preload("res://src/units/tank/tank.tscn")
const JetScene := preload("res://src/units/jet/jet.tscn")


func test_damage_stage_thresholds() -> void:
	assert_eq(DamageStages.stage_for(1.0), DamageStages.Stage.INTACT)
	assert_eq(DamageStages.stage_for(0.5), DamageStages.Stage.INTACT)
	assert_eq(DamageStages.stage_for(0.49), DamageStages.Stage.SMOKING)
	assert_eq(DamageStages.stage_for(0.2), DamageStages.Stage.BURNING)
	assert_eq(DamageStages.stage_for(0.0), DamageStages.Stage.INTACT, "tot = Wrack übernimmt")


func test_damage_stages_switch_smoke_and_fire() -> void:
	var stages := DamageStages.new()
	add_child_autofree(stages)
	stages.set_ratio(0.4)
	assert_true((stages.get_node("Smoke") as CPUParticles3D).emitting)
	assert_false((stages.get_node("Fire") as CPUParticles3D).emitting)
	stages.set_ratio(0.1)
	assert_true((stages.get_node("Fire") as CPUParticles3D).emitting)
	stages.set_ratio(0.9)
	assert_false((stages.get_node("Smoke") as CPUParticles3D).emitting)


func test_tank_smokes_when_damaged() -> void:
	var tank: Unit = TankScene.instantiate()
	add_child_autofree(tank)
	var stages := tank.get_node("DamageStages") as DamageStages
	assert_not_null(tank.get_node_or_null("VehicleDust"))
	tank.take_damage(tank.health.max_health * 0.6)
	assert_eq(stages.stage, DamageStages.Stage.SMOKING)


func test_soldier_has_no_damage_smoke() -> void:
	var soldier: Unit = UnitScene.instantiate()
	soldier.data = UnitData.new()
	add_child_autofree(soldier)
	assert_null(soldier.get_node_or_null("DamageStages"))
	assert_null(soldier.get_node_or_null("VehicleDust"))


func test_destroyed_tank_leaves_wreck() -> void:
	var holder := Node3D.new()
	add_child_autofree(holder)
	var tank: Unit = TankScene.instantiate()
	holder.add_child(tank)
	tank.global_position = Vector3(5, 0, 5)
	tank.take_damage(tank.health.max_health * 2.0)
	var wrecks := holder.get_children().filter(func(c: Node) -> bool: return c is Wreck)
	assert_eq(wrecks.size(), 1)
	var wreck := wrecks[0] as Wreck
	assert_almost_eq(wreck.global_position, Vector3(5, 0, 5), Vector3.ONE * 0.01)
	assert_gt(Wreck.visible_meshes(wreck).size(), 0)


func test_visible_meshes_skip_selection_ring() -> void:
	var tank: Unit = TankScene.instantiate()
	add_child_autofree(tank)
	for mesh in Wreck.visible_meshes(tank):
		assert_ne(mesh.name, &"SelectionRing")


func test_wreck_sinks_and_disappears() -> void:
	var holder := Node3D.new()
	add_child_autofree(holder)
	var wreck := Wreck.rubble(holder, Transform3D.IDENTITY, Vector3(6, 4, 6), 1)
	assert_gt(wreck.get_child_count(), 10)
	wreck._process(Wreck.LIFETIME + 1.0)
	assert_lt(wreck.position.y, 0.0)
	wreck._process(Wreck.SINK_TIME)
	assert_true(wreck.is_queued_for_deletion())


func test_destroyed_building_leaves_rubble() -> void:
	var holder := Node3D.new()
	add_child_autofree(holder)
	var building: Building = load("res://src/buildings/barracks/barracks.tscn").instantiate()
	holder.add_child(building)
	assert_not_null(building.get_node_or_null("DamageStages"))
	building.take_damage(building.health.max_health * 2.0)
	var rubble := holder.get_children().filter(func(c: Node) -> bool: return c is Wreck)
	assert_eq(rubble.size(), 1)


func test_dust_only_when_driving() -> void:
	assert_false(VehicleDust.should_emit(0.5, true))
	assert_true(VehicleDust.should_emit(5.0, true))
	assert_false(VehicleDust.should_emit(5.0, false))


func test_jet_has_afterburner_growing_with_speed() -> void:
	var jet: Unit = JetScene.instantiate()
	add_child_autofree(jet)
	assert_not_null(jet.find_child("Afterburner", true, false))
	assert_lt(Afterburner.intensity_for(10.0, 60.0), Afterburner.intensity_for(50.0, 60.0))
	assert_eq(Afterburner.intensity_for(0.0, 60.0), 0.15)
	assert_eq(Afterburner.intensity_for(200.0, 60.0), 1.0)


# --- AP 4.7–4.9 Modelle ---

func test_fit_transform_scales_centers_and_grounds() -> void:
	var box := AABB(Vector3(10, 5, 10), Vector3(400, 100, 200))
	var fitted := ModelFitter.fit_transform(box, 8.0, 0.0) * box
	assert_almost_eq(maxf(fitted.size.x, fitted.size.z), 8.0, 0.01)
	assert_almost_eq(fitted.position.y, 0.0, 0.01)
	assert_almost_eq(fitted.get_center().x, 0.0, 0.01)
	assert_almost_eq(fitted.get_center().z, 0.0, 0.01)
	var by_height := ModelFitter.fit_transform(box, 1.8, 90.0, true) * box
	assert_almost_eq(by_height.size.y, 1.8, 0.01)


func test_units_with_models_hide_placeholders() -> void:
	for path in ["res://src/units/tank/tank.tscn", "res://src/units/helicopter/helicopter.tscn",
			"res://src/units/jet/jet.tscn", "res://src/units/sniper/sniper.tscn"]:
		if not ResourceLoader.exists(path):
			continue
		var unit: Unit = (load(path) as PackedScene).instantiate()
		add_child_autofree(unit)
		assert_true(unit.has_model(), "%s hat ein Modell" % path)
		var model := unit.get_node("Model") as Node3D
		assert_not_null(model)
		assert_gt(unit.model_aabb.size.length(), 1.0, path)
		assert_almost_eq(unit.model_aabb.position.y, 0.0, 0.3, "%s steht auf dem Boden" % path)
