extends GutTest
## Tests für Einheitengruppen (ControlGroups) und die Typauswahl (SelectionMath.same_type).


class FakeUnit:
	extends RefCounted
	var data: Variant
	var alive := true

	func _init(type: Variant) -> void:
		data = type

	func is_alive() -> bool:
		return alive


func test_assign_replaces_group_and_moves_units() -> void:
	var groups := ControlGroups.new()
	var a := FakeUnit.new(1)
	var b := FakeUnit.new(1)
	groups.assign(0, [a, b])
	groups.assign(1, [b])
	assert_eq(groups.members(0), [a], "Einheit gehört nur zu einer Gruppe")
	assert_eq(groups.members(1), [b])
	assert_eq(groups.group_of(b), 1)
	groups.assign(0, [])
	assert_eq(groups.members(0), [])


func test_add_merges_without_duplicates() -> void:
	var groups := ControlGroups.new()
	var a := FakeUnit.new(1)
	var b := FakeUnit.new(2)
	groups.assign(2, [a])
	groups.add(2, [a, b])
	assert_eq(groups.members(2), [a, b])


func test_dead_units_drop_out() -> void:
	var groups := ControlGroups.new()
	var a := FakeUnit.new(1)
	var b := FakeUnit.new(1)
	groups.assign(3, [a, b])
	a.alive = false
	assert_eq(groups.members(3), [b])


func test_invalid_index_is_ignored() -> void:
	var groups := ControlGroups.new()
	groups.assign(-1, [FakeUnit.new(1)])
	groups.assign(ControlGroups.GROUP_COUNT, [FakeUnit.new(1)])
	assert_eq(groups.members(-1), [])
	assert_eq(groups.group_of(FakeUnit.new(1)), -1)


func test_double_tap_detection() -> void:
	var groups := ControlGroups.new()
	assert_false(groups.register_recall(0, 1.0))
	assert_true(groups.register_recall(0, 1.2), "zweimal schnell = Kamera hin")
	assert_false(groups.register_recall(0, 1.3), "dritter Tipp beginnt neu")
	assert_false(groups.register_recall(1, 1.4), "andere Gruppe")
	assert_false(groups.register_recall(1, 2.0), "zu langsam")


func test_key_labels() -> void:
	assert_eq(ControlGroups.key_label(0), "1")
	assert_eq(ControlGroups.key_label(8), "9")
	assert_eq(ControlGroups.key_label(9), "0")


func test_same_type_filters_by_data() -> void:
	var a := FakeUnit.new("soldat")
	var b := FakeUnit.new("panzer")
	var c := FakeUnit.new("soldat")
	assert_eq(SelectionMath.same_type([a, b, c], a), [a, c])
	assert_eq(SelectionMath.same_type([a, b], null), [])
