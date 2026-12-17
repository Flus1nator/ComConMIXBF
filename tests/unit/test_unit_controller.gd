extends GutTest
## Tests für die Basisklasse UnitController (Architekturregeln 2 und 3).

var _controller: UnitController
var _unit: Node3D


func before_each() -> void:
	_controller = UnitController.new()
	_unit = Node3D.new()
	add_child_autofree(_controller)
	add_child_autofree(_unit)


func test_starts_inactive_without_processing() -> void:
	assert_false(_controller.is_active())
	assert_null(_controller.unit)
	assert_false(_controller.is_physics_processing())
	assert_false(_controller.is_processing_unhandled_input())


func test_activate_takes_unit_and_enables_processing() -> void:
	watch_signals(_controller)
	_controller.activate(_unit)
	assert_true(_controller.is_active())
	assert_eq(_controller.unit, _unit)
	assert_true(_controller.is_physics_processing())
	assert_true(_controller.is_processing_unhandled_input())
	assert_signal_emitted_with_parameters(_controller, "activated", [_unit])


func test_deactivate_releases_unit_and_disables_processing() -> void:
	_controller.activate(_unit)
	watch_signals(_controller)
	_controller.deactivate()
	assert_false(_controller.is_active())
	assert_null(_controller.unit)
	assert_false(_controller.is_physics_processing())
	assert_false(_controller.is_processing_unhandled_input())
	assert_signal_emitted_with_parameters(_controller, "deactivated", [_unit])


func test_can_switch_between_units() -> void:
	var other := Node3D.new()
	add_child_autofree(other)
	_controller.activate(_unit)
	_controller.deactivate()
	_controller.activate(other)
	assert_eq(_controller.unit, other)
