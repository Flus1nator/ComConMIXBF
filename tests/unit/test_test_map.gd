extends GutTest
## Tests für die Testkarte: Navmesh wird gebacken, Startzonen sind verbunden.

const TestMapScene := preload("res://src/maps/test_map/test_map.tscn")

var _map: TestMap


func before_all() -> void:
	# Karte nur einmal laden und backen, das spart Zeit.
	_map = TestMapScene.instantiate()
	add_child(_map)
	# Navigationskarte synchronisiert sich mit dem nächsten Physik-Frame.
	await wait_physics_frames(3)


func after_all() -> void:
	_map.free()


func test_navmesh_is_baked() -> void:
	assert_true(_map.is_navigation_ready(), "Navmesh hat keine Polygone")


func test_each_team_has_six_spawn_points() -> void:
	assert_eq(_map.get_spawn_points(TestMap.Team.BLUE).size(), 6)
	assert_eq(_map.get_spawn_points(TestMap.Team.RED).size(), 6)


func test_path_from_blue_to_red_exists() -> void:
	var from := _map.get_start_zone_center(TestMap.Team.BLUE)
	var to := _map.get_start_zone_center(TestMap.Team.RED)
	var path := _get_path(from, to)
	assert_gt(path.size(), 1, "Kein Pfad zwischen den Startzonen")
	if path.size() > 0:
		assert_lt(path[-1].distance_to(to), 1.5, "Pfad endet nicht an der roten Startzone")


func test_hill_plateau_is_reachable() -> void:
	var from := _map.get_start_zone_center(TestMap.Team.BLUE)
	var top := Vector3(-8, 4, 8)
	var path := _get_path(from, top)
	assert_gt(path.size(), 1, "Kein Pfad auf das Plateau")
	if path.size() > 0:
		assert_lt(path[-1].distance_to(top), 1.5, "Pfad erreicht das Plateau nicht")
		assert_gt(path[-1].y, 3.5, "Pfad endet nicht oben auf dem Plateau")


func test_spawn_points_are_on_navmesh() -> void:
	var nav_map := _map.navigation_region.get_navigation_map()
	for team in [TestMap.Team.BLUE, TestMap.Team.RED]:
		for point in _map.get_spawn_points(team):
			var closest := NavigationServer3D.map_get_closest_point(nav_map, point)
			assert_lt(closest.distance_to(point), 0.5, "Spawnpunkt nicht auf dem Navmesh: %s" % point)


func _get_path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var nav_map := _map.navigation_region.get_navigation_map()
	return NavigationServer3D.map_get_path(nav_map, from, to, true)
