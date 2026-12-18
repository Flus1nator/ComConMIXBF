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


func test_vehicle_navmesh_is_baked_with_larger_radius() -> void:
	assert_gt(_map.vehicle_navigation_mesh.get_polygon_count(), 0, "Fahrzeug-Navmesh hat keine Polygone")
	assert_eq(_map.vehicle_navigation_mesh.agent_radius, TestMap.VEHICLE_AGENT_RADIUS)
	assert_gt(TestMap.VEHICLE_AGENT_RADIUS, _map.navigation_region.navigation_mesh.agent_radius)


func test_vehicle_path_between_vehicle_spawns_exists() -> void:
	await _await_map_sync(_map.vehicle_navigation_map, _map.get_vehicle_spawn(Teams.Team.BLUE))
	var from := _map.get_vehicle_spawn(Teams.Team.BLUE)
	var to := _map.get_vehicle_spawn(Teams.Team.RED)
	var path := NavigationServer3D.map_get_path(_map.vehicle_navigation_map, from, to, true)
	assert_gt(path.size(), 1, "Kein Fahrzeugpfad zwischen den Startzonen")
	if path.size() > 0:
		assert_lt(Vector2(path[-1].x - to.x, path[-1].z - to.z).length(), 2.0, "Fahrzeugpfad endet nicht in Rot")


func test_vehicle_navmesh_keeps_more_distance_to_walls() -> void:
	await _await_navigation_sync()
	await _await_map_sync(_map.vehicle_navigation_map, _map.get_vehicle_spawn(Teams.Team.BLUE))
	# Ein Punkt direkt an der Ostwand: das Fahrzeugnetz endet deutlich früher als das der Soldaten.
	var probe := Vector3(120, 0, 0)
	var soldier := NavigationServer3D.map_get_closest_point(_map.navigation_region.get_navigation_map(), probe)
	var vehicle := NavigationServer3D.map_get_closest_point(_map.vehicle_navigation_map, probe)
	assert_lt(vehicle.x, soldier.x - 1.0, "Fahrzeugnetz hält nicht mehr Abstand (Soldat %s, Fahrzeug %s)" % [soldier, vehicle])


## Wartet, bis `nav_map` synchronisiert ist und `probe` auf dem Netz liegt (höchstens 2 s).
func test_vehicle_navmesh_avoids_ponds_soldiers_wade() -> void:
	await _await_navigation_sync()
	await _await_map_sync(_map.vehicle_navigation_map, _map.get_vehicle_spawn(Teams.Team.BLUE))
	var pond := _map.get_node("Water/PondWest") as WaterBody
	var center := pond.global_position
	var vehicle_point := NavigationServer3D.map_get_closest_point(_map.vehicle_navigation_map, center)
	assert_false(pond.contains_point(vehicle_point), "Fahrzeug-Navmesh spart den Teich aus: %s" % vehicle_point)
	assert_gt(vehicle_point.distance_to(center), 5.0, "nächster Fahrzeugpunkt liegt am Ufer: %s" % vehicle_point)
	var soldier_point := NavigationServer3D.map_get_closest_point(_map.navigation_region.get_navigation_map(), center)
	assert_true(pond.contains_point(soldier_point), "Soldaten dürfen hindurchwaten: %s" % soldier_point)


func _await_map_sync(nav_map: RID, probe: Vector3) -> void:
	for _i in 120:
		if NavigationServer3D.map_get_iteration_id(nav_map) > 0 \
				and Vector2(NavigationServer3D.map_get_closest_point(nav_map, probe).x - probe.x,
					NavigationServer3D.map_get_closest_point(nav_map, probe).z - probe.z).length() < 1.0:
			return
		await wait_physics_frames(1)
	gut.p("Fahrzeugkarte nicht synchron: iteration=%d" % NavigationServer3D.map_get_iteration_id(nav_map))


func _get_path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var nav_map := _map.navigation_region.get_navigation_map()
	return NavigationServer3D.map_get_path(nav_map, from, to, true)
