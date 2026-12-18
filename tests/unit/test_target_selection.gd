extends GutTest
## Tests für TargetSelection (Zielwahl der KI, AP 1.12).

var _all_visible := func(_i: int) -> bool: return true


func _positions(list: Array) -> Array[Vector3]:
	var result: Array[Vector3] = []
	for p: Vector3 in list:
		result.append(p)
	return result


func test_picks_nearest_in_range() -> void:
	var positions := _positions([Vector3(0, 0, -30), Vector3(10, 0, 0), Vector3(0, 0, 50)])
	assert_eq(TargetSelection.pick_nearest(Vector3.ZERO, positions, 60.0, _all_visible), 1)


func test_nothing_in_range() -> void:
	var positions := _positions([Vector3(0, 0, -80), Vector3(90, 0, 0)])
	assert_eq(TargetSelection.pick_nearest(Vector3.ZERO, positions, 60.0, _all_visible), -1)


func test_empty_list() -> void:
	assert_eq(TargetSelection.pick_nearest(Vector3.ZERO, _positions([]), 60.0, _all_visible), -1)


func test_skips_targets_without_line_of_sight() -> void:
	var positions := _positions([Vector3(5, 0, 0), Vector3(20, 0, 0), Vector3(40, 0, 0)])
	var blocked := func(i: int) -> bool: return i != 0
	assert_eq(TargetSelection.pick_nearest(Vector3.ZERO, positions, 60.0, blocked), 1)
	var none := func(_i: int) -> bool: return false
	assert_eq(TargetSelection.pick_nearest(Vector3.ZERO, positions, 60.0, none), -1)


func test_line_of_sight_checked_only_in_range() -> void:
	var checked: Array[int] = []
	var record := func(i: int) -> bool:
		checked.append(i)
		return false
	var positions := _positions([Vector3(100, 0, 0), Vector3(10, 0, 0)])
	TargetSelection.pick_nearest(Vector3.ZERO, positions, 60.0, record)
	assert_eq(checked, [1] as Array[int])


func test_yaw_error() -> void:
	assert_almost_eq(TargetSelection.yaw_error_degrees(Vector3.FORWARD, Vector3(0, 5, -10)), 0.0, 0.01)
	assert_almost_eq(TargetSelection.yaw_error_degrees(Vector3.FORWARD, Vector3.RIGHT), 90.0, 0.01)
	assert_almost_eq(TargetSelection.yaw_error_degrees(Vector3.FORWARD, Vector3.BACK), 180.0, 0.01)


func test_pitch_to() -> void:
	assert_almost_eq(TargetSelection.pitch_to(Vector3.ZERO, Vector3(0, 10, -10)), PI / 4.0, 0.001)
	assert_almost_eq(TargetSelection.pitch_to(Vector3.ZERO, Vector3(0, -10, -10)), -PI / 4.0, 0.001)
	assert_almost_eq(TargetSelection.pitch_to(Vector3.ZERO, Vector3(10, 0, 0)), 0.0, 0.001)
