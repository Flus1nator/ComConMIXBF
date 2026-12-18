extends GutTest
## Tests für UnitCycle: Reihenfolge beim direkten Wechseln (AP 1.13).

var _a: Node3D
var _b: Node3D
var _c: Node3D
var _d: Node3D


func _node(x: float) -> Node3D:
	var n := Node3D.new()
	add_child_autofree(n)
	n.global_position = Vector3(x, 0, 0)
	return n


func before_each() -> void:
	_a = _node(0)
	_b = _node(30)
	_c = _node(10)
	_d = _node(20)


func test_without_selection_nearest_first() -> void:
	var cycle := UnitCycle.new()
	var all := [_a, _b, _c, _d]
	assert_eq(cycle.step(_a, all, [], 1), _c, "nächste = am nächsten")
	assert_eq(cycle.step(_c, all, [], 1), _d, "Reihenfolge bleibt fest, kein Hin und Her")
	assert_eq(cycle.step(_d, all, [], 1), _b)
	assert_eq(cycle.step(_b, all, [], 1), _a, "am Ende wieder vorne")


func test_previous_goes_backwards() -> void:
	var cycle := UnitCycle.new()
	var all := [_a, _b, _c, _d]
	assert_eq(cycle.step(_a, all, [], -1), _b, "vorige = am weitesten weg")
	assert_eq(cycle.step(_b, all, [], -1), _d)


func test_selection_order_wins() -> void:
	var cycle := UnitCycle.new()
	var all := [_a, _b, _c, _d]
	var selection := [_a, _b, _d]
	assert_eq(cycle.step(_a, all, selection, 1), _b)
	assert_eq(cycle.step(_b, all, selection, 1), _d)
	assert_eq(cycle.step(_d, all, selection, 1), _a)


func test_selection_ignored_if_current_not_in_it() -> void:
	var cycle := UnitCycle.new()
	assert_eq(cycle.step(_a, [_a, _b, _c, _d], [_b, _d], 1), _c)


func test_single_selected_unit_falls_back_to_distance() -> void:
	var cycle := UnitCycle.new()
	assert_eq(cycle.step(_a, [_a, _b, _c, _d], [_a], 1), _c)


func test_only_one_unit_gives_null() -> void:
	var cycle := UnitCycle.new()
	assert_null(cycle.step(_a, [_a], [], 1))
	assert_null(cycle.step(_a, [], [], 1))


func test_removed_units_are_skipped() -> void:
	var cycle := UnitCycle.new()
	var all := [_a, _b, _c, _d]
	assert_eq(cycle.step(_a, all, [], 1), _c)
	_d.free()
	assert_eq(cycle.step(_c, [_a, _b, _c, _d], [], 1), _b, "freigegebene Einheit fällt heraus")


func test_reset_rebuilds_from_new_position() -> void:
	var cycle := UnitCycle.new()
	var all := [_a, _b, _c, _d]
	cycle.step(_a, all, [], 1)
	cycle.reset()
	assert_eq(cycle.step(_b, all, [], 1), _d, "von b aus ist d am nächsten")
