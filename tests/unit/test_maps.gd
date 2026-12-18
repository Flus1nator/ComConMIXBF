extends GutTest
## Tests für Kartenformat, die drei neuen Karten und die Minikarte (Phase 4, Block S).

const MainScene := preload("res://src/main/main.tscn")


# --- AP 4.15 Kartenformat ---

func test_catalog_lists_four_maps_with_scenes() -> void:
	var infos := MapCatalog.all()
	assert_eq(infos.size(), 4)
	var ids: Array[StringName] = []
	for info in infos:
		assert_false(info.id in ids, "doppelte ID %s" % info.id)
		ids.append(info.id)
		assert_true(ResourceLoader.exists(info.scene_path), info.scene_path)
		assert_false(info.display_name.is_empty())
		assert_false(info.description.is_empty())
		assert_true(info.bounds.has_point(Vector2.ZERO), "Kartenmitte im Ursprung")
	assert_not_null(MapCatalog.find(&"river_valley"))
	assert_null(MapCatalog.find(&"nope"))


func test_selected_map_falls_back_to_test_map() -> void:
	var before := MapCatalog.selected_id
	MapCatalog.selected_id = &"unknown"
	assert_eq(MapCatalog.selected().id, MapCatalog.DEFAULT_ID)
	MapCatalog.selected_id = before


func test_camera_distance_scales_with_map() -> void:
	var info := MapInfo.new()
	info.bounds = Rect2(-100, -100, 200, 200)
	assert_almost_eq(info.camera_max_distance(), 210.0, 0.01)
	info.bounds = Rect2(-130, -210, 260, 420)
	assert_almost_eq(info.longest_side(), 420.0, 0.01)


func test_menu_text_names_size() -> void:
	var info := MapCatalog.find(&"harbor_town")
	assert_string_contains(MainMenu.map_text(info), "Hafenstadt · 300 × 360 m")
	assert_eq(MainMenu.map_text(null), "")


func test_create_battle_swaps_map() -> void:
	var battle := MatchSetup.create_battle(MapCatalog.find(&"mountain_pass"))
	var map := battle.get_node("Map")
	assert_true(map is MountainPass)
	assert_eq((map as GameMap).info.id, &"mountain_pass")
	battle.free()
	var default_battle := MatchSetup.create_battle(MapCatalog.find(&"test_map"))
	assert_true(default_battle.get_node("Map") is TestMap)
	default_battle.free()


func test_main_scene_applies_map_bounds() -> void:
	var main: Node = MainScene.instantiate()
	add_child_autofree(main)
	var camera := main.get_node("CommandCamera") as CommandCamera
	assert_almost_eq(camera.max_distance, 210.0, 0.01)
	assert_eq(PlacementRules.map_bounds, Rect2(-98, -98, 196, 196))
	assert_not_null(main.get_node_or_null("Hud/Minimap"))


func test_placement_in_rect() -> void:
	var rect := Rect2(-10, -20, 20, 40)
	assert_true(PlacementRules.in_rect(Vector3(0, 0, 15), Vector3(4, 2, 4), rect))
	assert_false(PlacementRules.in_rect(Vector3(0, 0, 19), Vector3(4, 2, 4), rect))
	assert_false(PlacementRules.in_rect(Vector3(9, 0, 0), Vector3(4, 2, 4), rect))


func test_terrain_features() -> void:
	var rect := Rect2(0, 0, 10, 10)
	assert_eq(TerrainMath.rect_weight(5, 5, rect, 4.0), 1.0)
	assert_eq(TerrainMath.rect_weight(20, 5, rect, 4.0), 0.0)
	assert_between(TerrainMath.rect_weight(12, 5, rect, 4.0), 0.01, 0.99)
	var flat := [{"rect": rect, "height": 0.0, "blend": 2.0}]
	assert_eq(TerrainMath.apply_features(7.0, 5, 5, flat), 0.0)
	assert_eq(TerrainMath.apply_features(7.0, 50, 5, flat), 7.0)
	var carve := [{"rect": rect, "height": -3.0, "mode": "add", "blend": 2.0}]
	assert_eq(TerrainMath.apply_features(1.0, 5, 5, carve), -2.0)


func test_fog_mesh_follows_ground() -> void:
	var mesh := FogOfWar.build_mesh(20.0, 4.0, func(x: float, _z: float) -> float: return 5.0 if x > 0.0 else 0.0)
	var vertices: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	assert_eq(vertices.size(), 11 * 11)
	for vertex in vertices:
		var expected := (5.0 if vertex.x > 0.0 else 0.0) + FogOfWar.HOVER
		assert_almost_eq(vertex.y, expected, 0.001)


# --- AP 4.19 Minikarte ---

func test_minimap_coordinates_round_trip() -> void:
	var bounds := Rect2(-130, -210, 260, 420)
	var size := Minimap.display_size(bounds)
	assert_almost_eq(size.y, Minimap.SIZE, 0.01)
	assert_lt(size.x, size.y)
	var world := Vector3(40, 0, -100)
	var point := Minimap.world_to_minimap(world, bounds, size)
	var back := Minimap.minimap_to_world(point, bounds, size)
	assert_almost_eq(back.x, world.x, 0.01)
	assert_almost_eq(back.z, world.z, 0.01)
	assert_eq(Minimap.world_to_minimap(Vector3(999, 0, 999), bounds, size), size)


func test_minimap_background_marks_water() -> void:
	var map: GameMap = load("res://src/maps/test_map/test_map.tscn").instantiate()
	add_child_autofree(map)
	var image := Minimap.render_background(map, 50)
	# Teich West liegt bei (-84, -32): Pixel (4, 17) bei 4 m pro Pixel.
	var water := image.get_pixel(4, 17)
	var grass := image.get_pixel(25, 40)
	assert_gt(water.b, water.g, "Wasser ist bläulich")
	assert_gt(grass.g, grass.b, "Wiese ist grün")


# --- AP 4.16–4.18 Karten ---

func _await_sync(nav_map: RID, probe: Vector3) -> void:
	for _i in 150:
		if NavigationServer3D.map_get_iteration_id(nav_map) > 0:
			var closest := NavigationServer3D.map_get_closest_point(nav_map, probe)
			if Vector2(closest.x - probe.x, closest.z - probe.z).length() < 1.5:
				return
		await wait_physics_frames(1)


## Große Karten synchronisieren ihre Navigationsregionen über mehrere Frames: warten, bis der Weg durchgeht.
func _await_path(nav_map: RID, from: Vector3, to: Vector3) -> PackedVector3Array:
	var path := PackedVector3Array()
	for _i in 150:
		path = NavigationServer3D.map_get_path(nav_map, from, to, true)
		if path.size() > 1 and path[path.size() - 1].distance_to(to) < 3.0:
			return path
		await wait_physics_frames(1)
	return path


func _check_map(id: StringName) -> GameMap:
	var info := MapCatalog.find(id)
	var map: GameMap = (load(info.scene_path) as PackedScene).instantiate()
	add_child_autofree(map)
	assert_eq(map.info.id, id)
	assert_true(map.is_navigation_ready(), "%s: Navmesh gebacken" % id)
	assert_gt(map.vehicle_navigation_mesh.get_polygon_count(), 0, "%s: Fahrzeug-Navmesh" % id)
	var bounds := map.get_bounds()
	for team in [Teams.Team.BLUE, Teams.Team.RED]:
		assert_not_null(map.get_headquarters(team), "%s: HQ %d" % [id, team])
		assert_eq(map.get_spawn_points(team).size(), 6)
		assert_eq(map.get_start_defense_positions(team).size(), 2)
		assert_true(bounds.has_point(Vector2(map.get_vehicle_spawn(team).x, map.get_vehicle_spawn(team).z)))
	var points := map.get_supply_points()
	assert_eq(points.size(), 5, "%s: fünf Nachschubpunkte" % id)
	for point in points:
		assert_true(bounds.has_point(Vector2(point.global_position.x, point.global_position.z)), String(point.name))
	return map


func _check_paths(map: GameMap) -> void:
	var blue := map.get_start_zone_center(Teams.Team.BLUE)
	var red := map.get_start_zone_center(Teams.Team.RED)
	var soldier_map := map.navigation_region.get_navigation_map()
	await _await_sync(soldier_map, blue)
	var path := await _await_path(soldier_map, blue, red)
	assert_gt(path.size(), 1, "Soldatenweg existiert")
	if path.size() > 1:
		assert_lt(path[path.size() - 1].distance_to(red), 3.0, "Soldatenweg erreicht die Gegnerbasis")
	var from := map.get_vehicle_spawn(Teams.Team.BLUE)
	var to := map.get_vehicle_spawn(Teams.Team.RED)
	await _await_sync(map.vehicle_navigation_map, from)
	var vehicle_path := await _await_path(map.vehicle_navigation_map, from, to)
	assert_gt(vehicle_path.size(), 1, "Fahrzeugweg existiert")
	if vehicle_path.size() > 1:
		assert_lt(vehicle_path[vehicle_path.size() - 1].distance_to(to), 4.0, "Fahrzeugweg erreicht die Gegnerbasis")
	for point in map.get_supply_points():
		var closest := NavigationServer3D.map_get_closest_point(soldier_map, point.global_position)
		assert_lt(closest.distance_to(point.global_position), 4.0, "%s erreichbar" % point.name)


func test_river_valley() -> void:
	var map := _check_map(&"river_valley")
	await _check_paths(map)
	# Fahrzeuge queren den Fluss nur über Brücken.
	var from := map.get_vehicle_spawn(Teams.Team.BLUE)
	var to := map.get_vehicle_spawn(Teams.Team.RED)
	var path := NavigationServer3D.map_get_path(map.vehicle_navigation_map, from, to, false)
	for point in path:
		if absf(point.z) < RiverValley.RIVER_HALF_WIDTH - 1.0:
			assert_true(RiverValley._near_any(point.x, RiverValley.BRIDGES_X, 5.0), "Flussquerung bei x=%.1f" % point.x)
	assert_eq(map.get_node("Water").get_children().filter(func(c: Node) -> bool: return c.name.begins_with("Ford")).size(), 2)


func test_harbor_town() -> void:
	var map := _check_map(&"harbor_town")
	await _check_paths(map)
	assert_gt(map.get_node("Navigation/Houses").get_child_count(), 30, "Altstadt mit vielen Häusern")


func test_mountain_pass() -> void:
	var map := _check_map(&"mountain_pass")
	await _check_paths(map)
	var fort := map.get_supply_points().filter(func(p: SupplyPoint) -> bool: return p.name == &"Fort")[0] as SupplyPoint
	assert_gt(fort.global_position.y, 8.0, "Fort liegt auf dem Sattel")
	assert_lt(map.ground_height(0, 182), 1.0, "Basis im Tal")
