extends GutTest
## Tests für Abstandhalten und gemeinsames Gruppentempo.


func test_no_push_when_far_apart() -> void:
	var push := GroupSteering.separation(Vector3.ZERO, 0.5, [Vector3(5, 0, 0)], [0.5])
	assert_almost_eq(push.length(), 0.0, 0.0001)


func test_push_points_away_from_neighbor() -> void:
	var push := GroupSteering.separation(Vector3.ZERO, 0.5, [Vector3(1, 0, 0)], [0.5])
	assert_lt(push.x, 0.0, "weg vom Nachbarn")
	assert_almost_eq(push.y, 0.0, 0.0001, "nur waagerecht")


func test_closer_and_bigger_neighbors_push_harder() -> void:
	var near := GroupSteering.separation(Vector3.ZERO, 0.5, [Vector3(0.6, 0, 0)], [0.5]).length()
	var far := GroupSteering.separation(Vector3.ZERO, 0.5, [Vector3(1.4, 0, 0)], [0.5]).length()
	assert_gt(near, far)
	var tank := GroupSteering.separation(Vector3.ZERO, 0.5, [Vector3(2.5, 0, 0)], [2.0]).length()
	var soldier := GroupSteering.separation(Vector3.ZERO, 0.5, [Vector3(2.5, 0, 0)], [0.5]).length()
	assert_gt(tank, soldier, "Panzer schiebt stärker als Soldat")


func test_same_position_still_pushes() -> void:
	var push := GroupSteering.separation(Vector3.ZERO, 0.5, [Vector3.ZERO], [0.5])
	assert_gt(push.length(), 0.0)


func test_blend_never_reverses_and_keeps_speed() -> void:
	var path := Vector3(0, 0, -0.5)
	var result := GroupSteering.blend(path, Vector3(0, 0, 3), 1.0)
	assert_lt(result.z, 0.0, "läuft weiter vorwärts")
	assert_almost_eq(result.length(), 0.5, 0.001, "Tempo bleibt")
	var side := GroupSteering.blend(Vector3(0, 0, -1), Vector3(1, 0, 0), 1.0)
	assert_gt(side.x, 0.1, "weicht seitlich aus")


func test_blend_without_push_is_unchanged() -> void:
	var path := Vector3(0.6, 0, -0.8)
	assert_almost_eq(GroupSteering.blend(path, Vector3.ZERO), path, Vector3.ONE * 0.001)


func test_group_moves_at_slowest_speed() -> void:
	assert_almost_eq(GroupSteering.speed_factor(10.0, 5.0, 30.0, 30.0), 0.5, 0.001)
	assert_almost_eq(GroupSteering.speed_factor(5.0, 5.0, 30.0, 30.0), 1.0, 0.001)


func test_stragglers_catch_up_and_leaders_wait() -> void:
	assert_almost_eq(GroupSteering.speed_factor(5.0, 5.0, 40.0, 30.0), 1.0, 0.001, "Nachzügler voll")
	assert_lt(GroupSteering.speed_factor(5.0, 5.0, 20.0, 30.0), 1.0, "Vorläufer bremst")
	assert_gte(GroupSteering.speed_factor(10.0, 1.0, 20.0, 30.0), GroupSteering.MIN_SPEED_FACTOR, "nie stehen bleiben")
