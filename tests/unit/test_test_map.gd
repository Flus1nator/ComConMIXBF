extends GutTest
## Tests für die Testkarte: Navmesh wird gebacken, Startzonen sind verbunden.

const TestMapScene := preload("res://src/maps/test_map/test_map.tscn")

var _map: TestMap


func before_all() -> void:
	# Karte nur einmal laden und backen, das spart Zeit.
	_map = TestMapScene.instantiate()
	add_child(_map)


## Wartet, bis die Navigationskarte das gebackene Navmesh übernommen hat
## (Synchronisation läuft in Physik-Frames), höchstens 2 Sekunden.
func _await_navigation_sync() -> void:
	var nav_map := _map.navigation_region.get_navigation_map()
	var probe := _map.get_start_zone_center(Teams.Team.BLUE)
	for _i in 120:
		# Vor der ersten Synchronisation (iteration 0) sind Abfragen ein Engine-Fehler.
		if NavigationServer3D.map_get_iteration_id(nav_map) > 0 \
				and NavigationServer3D.map_get_closest_point(nav_map, probe).distance_to(probe) < 1.0:
			return
		await wait_physics_frames(1)
	gut.p("Navigation nicht synchron: iteration=%d regions=%d polygons=%d" % [
		NavigationServer3D.map_get_iteration_id(nav_map),
		NavigationServer3D.map_get_regions(nav_map).size(),
		_map.navigation_region.navigation_mesh.get_polygon_count()])


func after_all() -> void:
	_map.free()


func test_navmesh_is_baked() -> void:
	assert_true(_map.is_navigation_ready(), "Navmesh hat keine Polygone")


func test_each_team_has_six_spawn_points() -> void:
	assert_eq(_map.get_spawn_points(Teams.Team.BLUE).size(), 6)
	assert_eq(_map.get_spawn_points(Teams.Team.RED).size(), 6)


func test_path_from_blue_to_red_exists() -> void:
	await _await_navigation_sync()
	var from := _map.get_start_zone_center(Teams.Team.BLUE)
	var to := _map.get_start_zone_center(Teams.Team.RED)
	var path := _get_path(from, to)
	assert_gt(path.size(), 1, "Kein Pfad zwischen den Startzonen")
	if path.size() > 0:
		assert_lt(path[-1].distance_to(to), 1.5, "Pfad endet nicht an der roten Startzone")


func test_hill_plateau_is_reachable() -> void:
	await _await_navigation_sync()
	var from := _map.get_start_zone_center(Teams.Team.BLUE)
	var top := Vector3(-8, 4, 8)
	var path := _get_path(from, top)
	assert_gt(path.size(), 1, "Kein Pfad auf das Plateau")
	if path.size() > 0:
		assert_lt(path[-1].distance_to(top), 1.5, "Pfad erreicht das Plateau nicht")
		assert_gt(path[-1].y, 3.5, "Pfad endet nicht oben auf dem Plateau")


func test_spawn_points_are_on_navmesh() -> void:
	await _await_navigation_sync()
	var nav_map := _map.navigation_region.get_navigation_map()
	for team in [Teams.Team.BLUE, Teams.Team.RED]:
		for point in _map.get_spawn_points(team):
			var closest := NavigationServer3D.map_get_closest_point(nav_map, point)
			# Das Navmesh liegt einige Zentimeter über dem Boden, daher Höhe großzügiger prüfen.
			var horizontal := Vector2(closest.x - point.x, closest.z - point.z).length()
			assert_lt(horizontal, 0.3, "Spawnpunkt nicht auf dem Navmesh: %s" % point)
			assert_lt(absf(closest.y - point.y), 1.0, "Spawnpunkt zu weit über/unter dem Navmesh: %s" % point)


func test_ramps_are_solid_underneath() -> void:
	# Früher waren die Rampen dünne Platten mit Hohlraum darunter, in dem Soldaten hängen blieben.
	await wait_physics_frames(2)
	var space := _map.get_world_3d().direct_space_state
	for point in [Vector3(18, 1.0, 1), Vector3(-18, 1.0, -1), Vector3(1, 1.0, 18), Vector3(-1, 1.0, -18)]:
		var query := PhysicsPointQueryParameters3D.new()
		query.position = point
		var hits := space.intersect_point(query)
		assert_gt(hits.size(), 0, "Unter der Rampe ist ein Hohlraum bei %s" % point)


func _get_path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var nav_map := _map.navigation_region.get_navigation_map()
	return NavigationServer3D.map_get_path(nav_map, from, to, true)
