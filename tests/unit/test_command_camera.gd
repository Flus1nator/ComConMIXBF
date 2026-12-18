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


func test_zoomed_out_camera_sees_whole_test_map() -> void:
	_cam.global_position = Vector3.ZERO
	_cam.set_distance(_cam.max_distance)
	# Seitenverhältnis wie ein 16:9-Fenster: Ecken der 200 × 200 m Karte (plus Rand) im Sichtkegel.
	for corner: Vector3 in [Vector3(-100, 0, -100), Vector3(100, 0, -100), Vector3(-100, 0, 100), Vector3(100, 0, 100)]:
		var local := _cam.camera.global_transform.affine_inverse() * corner
		assert_lt(local.z, 0.0, "Ecke %s liegt vor der Kamera" % corner)
		var half_v := tan(deg_to_rad(_cam.camera.fov * 0.5))
		var half_h := half_v * 16.0 / 9.0
		assert_lt(absf(local.y / -local.z), half_v, "Ecke %s passt senkrecht ins Bild" % corner)
		assert_lt(absf(local.x / -local.z), half_h, "Ecke %s passt waagerecht ins Bild" % corner)


func test_tilt_changes_pitch_independent_of_zoom() -> void:
	_cam.set_distance(60.0)
	var before := _cam.get_pitch()
	_cam.add_tilt(10.0)
	assert_almost_eq(_cam.get_pitch(), before + 10.0, 0.01, "flacher gekippt")
	assert_almost_eq(_cam.get_distance(), 60.0, 0.01, "Zoom bleibt")
	_cam.add_tilt(-200.0)
	assert_almost_eq(_cam.get_pitch(), _cam.steepest_pitch, 0.01, "nie steiler als senkrecht")
	_cam.add_tilt(400.0)
	assert_almost_eq(_cam.get_pitch(), _cam.flattest_pitch, 0.01, "nie flacher als die Grenze")


func test_tilt_with_keys() -> void:
	_cam.set_distance(60.0)
	var before := _cam.get_pitch()
	Input.action_press("cam_tilt_up")
	_simulate(0.25)
	Input.action_release("cam_tilt_up")
	assert_gt(_cam.get_pitch(), before + 5.0, "Bild auf kippt Richtung Horizont")


func test_zoom_steps_grow_with_distance() -> void:
	assert_gt(CommandCameraMath.zoom_step_for(200.0, 8.0, 45.0), CommandCameraMath.zoom_step_for(20.0, 8.0, 45.0))
	assert_eq(CommandCameraMath.zoom_step_for(20.0, 8.0, 45.0), 8.0)
