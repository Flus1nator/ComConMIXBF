extends GutTest
## Tests für die Rechenlogik der Kommandokamera.

const BOUNDS := Rect2(-95.0, -95.0, 190.0, 190.0)


func test_clamp_keeps_inside_position() -> void:
	var p := Vector3(10, 0, -20)
	assert_eq(CommandCameraMath.clamp_to_bounds(p, BOUNDS), p)


func test_clamp_limits_outside_position_and_keeps_height() -> void:
	var clamped := CommandCameraMath.clamp_to_bounds(Vector3(200, 3, -300), BOUNDS)
	assert_eq(clamped, Vector3(95, 3, -95))


func test_zoom_in_reduces_distance_within_limits() -> void:
	assert_eq(CommandCameraMath.zoom_distance(40.0, 1.0, 8.0, 12.0, 110.0), 32.0)
	assert_eq(CommandCameraMath.zoom_distance(15.0, 1.0, 8.0, 12.0, 110.0), 12.0)
	assert_eq(CommandCameraMath.zoom_distance(108.0, -1.0, 8.0, 12.0, 110.0), 110.0)


func test_zoom_ratio_and_pitch() -> void:
	assert_eq(CommandCameraMath.zoom_ratio(12.0, 12.0, 110.0), 0.0)
	assert_eq(CommandCameraMath.zoom_ratio(110.0, 12.0, 110.0), 1.0)
	assert_eq(CommandCameraMath.zoom_ratio(5.0, 10.0, 10.0), 0.0)
	assert_almost_eq(CommandCameraMath.pitch_for_zoom(0.5, -40.0, -70.0), -55.0, 0.001)


func test_camera_offset_points_at_pivot() -> void:
	var offset := CommandCameraMath.camera_offset(50.0, -45.0)
	assert_almost_eq(offset.length(), 50.0, 0.001)
	assert_almost_eq(offset.y, offset.z, 0.001, "Bei -45° sind Höhe und Abstand gleich")
	assert_gt(offset.y, 0.0)


func test_pan_speed_scales_with_distance() -> void:
	assert_almost_eq(CommandCameraMath.pan_speed(30.0, 90.0, 45.0), 60.0, 0.001)
	assert_almost_eq(CommandCameraMath.pan_speed(30.0, 45.0, 45.0), 30.0, 0.001)


func test_edge_pan_direction() -> void:
	var size := Vector2(1600, 900)
	assert_eq(CommandCameraMath.edge_pan_direction(Vector2(800, 450), size, 10.0), Vector2.ZERO)
	assert_eq(CommandCameraMath.edge_pan_direction(Vector2(2, 450), size, 10.0), Vector2(-1, 0))
	assert_eq(CommandCameraMath.edge_pan_direction(Vector2(1599, 1), size, 10.0), Vector2(1, -1))
	assert_eq(CommandCameraMath.edge_pan_direction(Vector2(800, 895), size, 10.0), Vector2(0, 1))
	assert_eq(CommandCameraMath.edge_pan_direction(Vector2(-5, 450), size, 10.0), Vector2.ZERO)


func test_pan_vector_follows_camera_yaw() -> void:
	# Ohne Drehung: "vorwärts" (y = -1) ist -Z.
	assert_almost_eq(CommandCameraMath.pan_vector(Vector2(0, -1), 0.0), Vector3(0, 0, -1), Vector3.ONE * 0.001)
	# Um 90° nach links gedreht: "vorwärts" zeigt nach -X.
	assert_almost_eq(CommandCameraMath.pan_vector(Vector2(0, -1), PI / 2.0), Vector3(-1, 0, 0), Vector3.ONE * 0.001)
	# Diagonal wird auf Länge 1 begrenzt.
	assert_almost_eq(CommandCameraMath.pan_vector(Vector2(1, 1), 0.0).length(), 1.0, 0.001)
