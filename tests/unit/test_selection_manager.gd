extends GutTest
## Tests für den SelectionManager mit echten Einheiten und Kamera.

const UnitScene := preload("res://src/units/unit.tscn")

var _manager: SelectionManager
var _camera: Camera3D
var _blue: Array[Unit] = []
var _red: Unit


func _make_unit(team: Teams.Team, pos: Vector3) -> Unit:
	var unit: Unit = UnitScene.instantiate()
	unit.team = team
	add_child_autofree(unit)
	unit.global_position = pos
	return unit


func before_each() -> void:
	_manager = SelectionManager.new()
	add_child_autofree(_manager)
	_camera = Camera3D.new()
	add_child_autofree(_camera)
	_camera.global_position = Vector3(0, 30, 30)
	_camera.look_at(Vector3.ZERO, Vector3.UP)
	_blue = [_make_unit(Teams.Team.BLUE, Vector3(-3, 0, 0)), _make_unit(Teams.Team.BLUE, Vector3(3, 0, 0))]
	_red = _make_unit(Teams.Team.RED, Vector3(0, 0, -3))


func test_select_only_own_units() -> void:
	_manager.select_units([_blue[0], _red])
	assert_eq(_manager.get_selected(), [_blue[0]])
	assert_true(_blue[0].is_selected)
	assert_false(_red.is_selected)


func test_selection_ring_follows_selection() -> void:
	_manager.select_units([_blue[0]])
	assert_true(_blue[0].get_node("SelectionRing").visible)
	_manager.select_units([_blue[1]])
	assert_false(_blue[0].get_node("SelectionRing").visible)
	assert_true(_blue[1].get_node("SelectionRing").visible)


func test_clear_selection_emits() -> void:
	_manager.select_units(_blue)
	watch_signals(_manager)
	_manager.clear_selection()
	assert_false(_manager.has_selection())
	assert_signal_emitted_with_parameters(_manager, "selection_changed", [[]])


func test_box_select_whole_screen_selects_all_own_units() -> void:
	var size := _camera.get_viewport().get_visible_rect().size
	_manager.box_select(Rect2(Vector2.ZERO, size), _camera, false)
	var selected := _manager.get_selected()
	assert_eq(selected.size(), 2)
	assert_false(selected.has(_red))


func test_box_select_left_half_selects_left_unit() -> void:
	var size := _camera.get_viewport().get_visible_rect().size
	_manager.box_select(Rect2(Vector2.ZERO, Vector2(size.x * 0.5, size.y)), _camera, false)
	assert_eq(_manager.get_selected(), [_blue[0]])


func test_removed_unit_leaves_selection() -> void:
	_manager.select_units(_blue)
	_blue[0].free()
	assert_eq(_manager.get_selected().size(), 1)


func test_double_click_type_selects_visible_units_of_same_type() -> void:
	var other_type := _make_unit(Teams.Team.BLUE, Vector3(0, 0, 3))
	other_type.data = other_type.data.duplicate()
	other_type.data.display_name = "Anderer Typ"
	_blue[0].data = _blue[1].data
	_manager.select_same_type(_blue[0], _camera)
	var selected := _manager.get_selected()
	assert_eq(selected.size(), 2, "beide Einheiten gleichen Typs")
	assert_false(selected.has(other_type))
	assert_false(selected.has(_red))


func test_control_group_assign_and_recall() -> void:
	_manager.select_units([_blue[0]])
	_manager.assign_group(0)
	_manager.select_units([_blue[1]])
	_manager.assign_group(1)
	_manager.clear_selection()
	assert_eq(_manager.recall_group(0), [_blue[0]])
	assert_eq(_manager.get_selected(), [_blue[0]])
	_manager.recall_group(1)
	assert_eq(_manager.get_selected(), [_blue[1]])
