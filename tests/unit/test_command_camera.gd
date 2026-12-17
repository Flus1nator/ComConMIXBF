extends GutTest
## Szenentest für die Kommandokamera (Zoom, Begrenzung, Modusabhängigkeit).

const CameraScene := preload("res://src/camera/command_camera.tscn")

var _cam: CommandCamera


func before_each() -> void:
	_cam = CameraScene.instantiate()
	_cam.edge_pan_enabled = false
	add_child_autofree(_cam)


func after_each() -> void:
	ModeManager.release()


func _press(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	_cam._unhandled_input(event)


## Treibt die Kamera mit festen Zeitschritten an (unabhängig von der Headless-Bildrate).
func _simulate(seconds: float) -> void:
	var step := 1.0 / 60.0
	for _i in int(seconds / step):
		_cam._process(step)


func test_zoom_in_moves_camera_closer() -> void:
	var before := _cam.get_distance()
	_press("cam_zoom_in")
	_simulate(0.5)
	assert_lt(_cam.get_distance(), before)
	assert_almost_eq(_cam.camera.position.length(), _cam.get_distance(), 0.01)


func test_zoom_respects_minimum() -> void:
	for _i in 30:
		_press("cam_zoom_in")
	_simulate(3.0)
	assert_almost_eq(_cam.get_distance(), _cam.min_distance, 0.05)


func test_focus_on_is_clamped_to_bounds() -> void:
	_cam.focus_on(Vector3(500, 0, -500))
	assert_eq(_cam.global_position, Vector3(95, 0, -95))


func test_camera_inactive_in_direct_mode() -> void:
	var dummy := Node3D.new()
	add_child_autofree(dummy)
	ModeManager.possess(dummy)
	assert_false(_cam.is_processing())
	ModeManager.release()
	assert_true(_cam.is_processing())
