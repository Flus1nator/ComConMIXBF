extends GutTest
## Tests für Gelände, Vegetation und Wasser (Phase 4, Block P).

const UnitScene := preload("res://src/units/unit.tscn")
const TankScene := preload("res://src/units/tank/tank.tscn")
const TestMapScene := preload("res://src/maps/test_map/test_map.tscn")


# --- AP 4.4 Gelände ---

func test_ring_mask_is_flat_inside_and_full_outside() -> void:
	assert_eq(TerrainMath.ring_mask(0.0, 0.0, 100.0, 50.0), 0.0)
	assert_eq(TerrainMath.ring_mask(99.0, -99.0, 100.0, 50.0), 0.0)
	assert_eq(TerrainMath.ring_mask(160.0, 0.0, 100.0, 50.0), 1.0)
	var mid := TerrainMath.ring_mask(125.0, 0.0, 100.0, 50.0)
	assert_between(mid, 0.01, 0.99)
	assert_gt(TerrainMath.ring_mask(140.0, 0.0, 100.0, 50.0), mid)


func test_height_is_zero_in_flat_playfield_and_positive_outside() -> void:
	for noise_value in [-1.0, 0.0, 1.0]:
		assert_eq(TerrainMath.height(noise_value, 10.0, -40.0, 30.0, 0.0, 100.0, 50.0), 0.0)
		assert_gt(TerrainMath.height(noise_value, 200.0, 0.0, 30.0, 0.0, 100.0, 50.0), 0.0)
	assert_almost_eq(TerrainMath.height(1.0, 300.0, 300.0, 30.0, 0.0, 100.0, 50.0), 30.0, 0.001)


func test_slope_and_normals() -> void:
	assert_almost_eq(TerrainMath.slope(Vector3.UP), 0.0, 0.001)
	assert_almost_eq(TerrainMath.slope(Vector3.RIGHT), 1.0, 0.001)
	assert_eq(TerrainMath.normal_from_heights(0, 0, 0, 0, 2.0), Vector3.UP)
	var tilted := TerrainMath.normal_from_heights(2.0, 0.0, 0.0, 0.0, 1.0)
	assert_gt(tilted.x, 0.0, "Normale zeigt vom höheren Nachbarn weg")


func _make_terrain(hole: float = 0.0) -> Terrain:
	var terrain := Terrain.new()
	terrain.size = 400.0
	terrain.resolution = 41
	terrain.inner_half_extent = 100.0
	terrain.ramp = 40.0
	terrain.hole_half_extent = hole
	add_child_autofree(terrain)
	return terrain


func test_terrain_builds_mesh_and_collision() -> void:
	var terrain := _make_terrain()
	assert_not_null(terrain.get_mesh())
	assert_almost_eq(terrain.cell_size(), 10.0, 0.001)
	var collision := terrain.get_node_or_null("Collision") as CollisionShape3D
	assert_not_null(collision)
	assert_true(collision.shape is ConcavePolygonShape3D)
	assert_eq(terrain.height_at(0.0, 0.0), 0.0)
	assert_gt(terrain.height_at(190.0, 190.0), 0.0)


func test_terrain_hole_removes_center_triangles() -> void:
	var full := _make_terrain()
	var holed := _make_terrain(60.0)
	var full_indices: PackedInt32Array = full.get_mesh().surface_get_arrays(0)[Mesh.ARRAY_INDEX]
	var holed_indices: PackedInt32Array = holed.get_mesh().surface_get_arrays(0)[Mesh.ARRAY_INDEX]
	assert_lt(holed_indices.size(), full_indices.size())
	# 12 × 12 Zellen (je 10 m) liegen ganz in ±60 m, das sind 144 Quads = 864 Indizes.
	assert_eq(full_indices.size() - holed_indices.size(), 864)


# --- AP 4.5 Vegetation ---

func test_scatter_points_are_reproducible_and_avoid_exclusions() -> void:
	var area := Rect2(-50, -50, 100, 100)
	var excluded: Array[Rect2] = [Rect2(-10, -10, 20, 20)]
	var first := VegetationScatter.scatter_points(5, area, 300, excluded)
	var second := VegetationScatter.scatter_points(5, area, 300, excluded)
	assert_eq(first, second)
	assert_eq(first.size(), 300)
	for point in first:
		assert_true(area.has_point(point))
		assert_false(excluded[0].has_point(point))
	assert_ne(VegetationScatter.scatter_points(6, area, 300, excluded), first)


func test_scatter_gives_up_when_area_is_fully_excluded() -> void:
	var area := Rect2(0, 0, 10, 10)
	var excluded: Array[Rect2] = [Rect2(-1, -1, 12, 12)]
	assert_eq(VegetationScatter.scatter_points(1, area, 50, excluded).size(), 0)


func test_scaled_count_follows_density() -> void:
	assert_eq(VegetationScatter.scaled_count(1000, 0.35), 350)
	assert_eq(VegetationScatter.scaled_count(1000, 0.0), 0)
	assert_eq(VegetationScatter.scaled_count(1000, -1.0), 0)


func test_vegetation_density_grows_with_preset() -> void:
	var previous := -1.0
	for preset in [GraphicsSettings.Preset.LOW, GraphicsSettings.Preset.MEDIUM, GraphicsSettings.Preset.HIGH,
			GraphicsSettings.Preset.ULTRA]:
		var density := float(GraphicsSettings.preset_values(preset)["vegetation_density"])
		assert_gt(density, previous)
		previous = density


func test_scatter_node_builds_multimesh_per_part() -> void:
	for kind in [VegetationScatter.Kind.GRASS, VegetationScatter.Kind.BUSH, VegetationScatter.Kind.CONIFER,
			VegetationScatter.Kind.BROADLEAF]:
		var scatter := VegetationScatter.new()
		scatter.kind = kind
		scatter.count = 40
		scatter.area = Rect2(-20, -20, 40, 40)
		add_child_autofree(scatter)
		var expected := VegetationScatter.scaled_count(40, scatter.current_density())
		assert_eq(scatter.get_instance_count(), expected)
		var parts := 2 if kind in [VegetationScatter.Kind.CONIFER, VegetationScatter.Kind.BROADLEAF] else 1
		var instances := scatter.get_children().filter(func(c: Node) -> bool: return c is MultiMeshInstance3D)
		assert_eq(instances.size(), parts)


func test_trees_stand_on_terrain() -> void:
	var terrain := _make_terrain()
	var scatter := VegetationScatter.new()
	scatter.kind = VegetationScatter.Kind.CONIFER
	scatter.count = 20
	scatter.area = Rect2(150, 150, 40, 40)
	add_child_autofree(scatter)
	scatter.terrain_path = scatter.get_path_to(terrain)
	scatter.build()
	await wait_physics_frames(1)
	var instance: MultiMeshInstance3D = null
	for child in scatter.get_children():
		if child is MultiMeshInstance3D and not child.is_queued_for_deletion():
			instance = child
	var transform := instance.multimesh.get_instance_transform(0)
	assert_almost_eq(transform.origin.y, terrain.height_at(transform.origin.x, transform.origin.z), 0.01)


# --- AP 4.6 Wasser ---

func test_speed_factor_only_slows_infantry() -> void:
	var soldier := UnitData.new()
	var tank := UnitData.new()
	tank.is_vehicle = true
	var heli := UnitData.new()
	heli.is_vehicle = true
	heli.is_aircraft = true
	assert_eq(WaterBody.speed_factor_for(soldier, 0.5), 0.5)
	assert_eq(WaterBody.speed_factor_for(tank, 0.5), 1.0)
	assert_eq(WaterBody.speed_factor_for(heli, 0.5), 1.0)
	assert_eq(WaterBody.speed_factor_for(null, 0.5), 1.0)


func test_terrain_speed_factor_slows_unit_velocity() -> void:
	var unit: Unit = UnitScene.instantiate()
	var data := UnitData.new()
	data.move_speed = 6.0
	data.acceleration = 1000.0
	unit.data = data
	add_child_autofree(unit)
	unit.move_direction = Vector3.FORWARD
	var normal := unit.compute_velocity(Vector3.ZERO, 1.0, true)
	unit.terrain_speed_factor = 0.5
	var wading := unit.compute_velocity(Vector3.ZERO, 1.0, true)
	assert_almost_eq(wading.length(), normal.length() * 0.5, 0.01)


func _make_water() -> WaterBody:
	var water := WaterBody.new()
	water.size = Vector2(10, 6)
	add_child_autofree(water)
	water.global_position = Vector3(20, 0, -5)
	return water


func test_water_builds_surface_area_and_blocker() -> void:
	var water := _make_water()
	assert_not_null(water.get_node_or_null("Surface"))
	assert_not_null(water.get_node_or_null("Area"))
	var blocker := water.get_node_or_null("VehicleBlocker") as StaticBody3D
	assert_not_null(blocker)
	assert_true(blocker.get_collision_layer_value(WaterBody.VEHICLE_BLOCKER_LAYER))
	assert_false(blocker.get_collision_layer_value(1), "Soldaten (Maske 1) laufen durch")
	assert_true(water.is_in_group(WaterBody.NAV_BLOCKER_GROUP))


func test_water_outline_and_contains() -> void:
	var water := _make_water()
	var outline := water.get_obstruction_outline()
	assert_eq(outline.size(), 4)
	assert_eq(outline[0], Vector3(15, 0, -8))
	assert_eq(outline[2], Vector3(25, 0, -2))
	assert_true(water.contains_point(Vector3(21, 0, -4)))
	assert_false(water.contains_point(Vector3(30, 0, -4)))


func test_water_slows_entering_soldier_and_resets_on_exit() -> void:
	var water := _make_water()
	var unit: Unit = UnitScene.instantiate()
	unit.data = UnitData.new()
	add_child_autofree(unit)
	water._on_body_entered(unit)
	assert_eq(unit.terrain_speed_factor, water.wade_factor)
	water._on_body_exited(unit)
	assert_eq(unit.terrain_speed_factor, 1.0)


func test_ground_vehicles_collide_with_water_blocker_soldiers_do_not() -> void:
	var tank: Unit = TankScene.instantiate()
	add_child_autofree(tank)
	assert_true(tank.get_collision_mask_value(WaterBody.VEHICLE_BLOCKER_LAYER))
	var soldier: Unit = UnitScene.instantiate()
	soldier.data = UnitData.new()
	add_child_autofree(soldier)
	assert_false(soldier.get_collision_mask_value(WaterBody.VEHICLE_BLOCKER_LAYER))


# --- Testkarte ---

func test_test_map_has_terrain_water_and_vegetation() -> void:
	var map: Node3D = TestMapScene.instantiate()
	add_child_autofree(map)
	var terrain := map.get_node_or_null("Terrain") as Terrain
	assert_not_null(terrain)
	assert_eq(terrain.height_at(0.0, 0.0), 0.0, "Spielfeld bleibt flach")
	assert_gt(terrain.height_at(250.0, 250.0), 5.0, "Hügel rahmen die Karte")
	assert_eq(map.get_node("Water").get_child_count(), 2)
	for path in ["Vegetation/Grass", "Vegetation/Bushes", "Vegetation/Conifers", "Vegetation/Broadleaf"]:
		var scatter := map.get_node_or_null(path) as VegetationScatter
		assert_not_null(scatter, path)
		assert_gt(scatter.get_instance_count(), 0, path)


func test_vehicle_navmesh_avoids_ponds() -> void:
	var map: TestMap = TestMapScene.instantiate()
	add_child_autofree(map)
	await wait_physics_frames(3)
	var pond := map.get_node("Water/PondWest") as WaterBody
	var center := pond.global_position
	var vehicle_point := NavigationServer3D.map_get_closest_point(map.vehicle_navigation_map, center)
	assert_false(pond.contains_point(vehicle_point), "Fahrzeug-Navmesh spart den Teich aus")
	var soldier_map := map.navigation_region.get_navigation_map()
	var soldier_point := NavigationServer3D.map_get_closest_point(soldier_map, center)
	assert_true(pond.contains_point(soldier_point), "Soldaten dürfen hindurchwaten")
