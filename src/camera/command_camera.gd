class_name CommandCamera
extends Node3D
## Kommandokamera (RTS): Drehpunkt am Boden, Kamera als Kind darüber.
##
## Schwenken: cam_pan_* oder Bildschirmrand · Zoomen: cam_zoom_in/out (Mausrad) ·
## Drehen: cam_rotate_left/right oder cam_rotate_drag (mittlere Maustaste ziehen).
## Ist nur in der Kommandoansicht aktiv (reagiert auf ModeManager.mode_changed).

@export_group("Schwenken")
## Geschwindigkeit in m/s bei der Referenz-Zoomdistanz.
@export var pan_speed: float = 35.0
@export var reference_distance: float = 45.0
@export var edge_pan_enabled: bool = true
## Breite des Randbereichs in Pixeln, der das Schwenken auslöst.
@export var edge_margin: float = 10.0
## Bewegungsbereich des Drehpunkts (x/z), passend zur Testkarte.
@export var bounds: Rect2 = Rect2(-95.0, -95.0, 190.0, 190.0)

@export_group("Zoom")
@export var min_distance: float = 12.0
@export var max_distance: float = 110.0
@export var zoom_step: float = 8.0
@export var zoom_smoothing: float = 10.0
## Neigung nah/fern in Grad (negativ = nach unten).
@export var near_pitch: float = -38.0
@export var far_pitch: float = -68.0

@export_group("Drehen")
@export var rotate_speed: float = 100.0
@export var drag_rotate_sensitivity: float = 0.25

@onready var camera: Camera3D = $Camera3D

var _distance: float
var _target_distance: float
var _dragging := false


func _ready() -> void:
	_target_distance = clampf(reference_distance, min_distance, max_distance)
	_distance = _target_distance
	_apply_zoom()
	if has_node("/root/ModeManager"):
		ModeManager.mode_changed.connect(_on_mode_changed)
		ModeManager.unit_released.connect(_on_unit_released)
		_set_active(ModeManager.is_command_mode())


func _process(delta: float) -> void:
	_update_rotation(delta)
	_update_pan(delta)
	_update_zoom(delta)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("cam_zoom_in"):
		_target_distance = CommandCameraMath.zoom_distance(_target_distance, 1.0, zoom_step, min_distance, max_distance)
	elif event.is_action_pressed("cam_zoom_out"):
		_target_distance = CommandCameraMath.zoom_distance(_target_distance, -1.0, zoom_step, min_distance, max_distance)
	elif event.is_action_pressed("cam_rotate_drag"):
		_dragging = true
	elif event.is_action_released("cam_rotate_drag"):
		_dragging = false
	elif event is InputEventMouseMotion and _dragging:
		rotate_y(deg_to_rad(-(event as InputEventMouseMotion).relative.x * drag_rotate_sensitivity))


## Setzt den Drehpunkt sofort auf eine Position (z. B. die zuletzt gesteuerte Einheit).
func focus_on(world_position: Vector3) -> void:
	global_position = CommandCameraMath.clamp_to_bounds(
		Vector3(world_position.x, global_position.y, world_position.z), bounds)


## Aktuelle Zoomdistanz (für Tests und Debug-Anzeige).
func get_distance() -> float:
	return _distance


func _update_rotation(delta: float) -> void:
	var turn := Input.get_axis("cam_rotate_right", "cam_rotate_left")
	if turn != 0.0:
		rotate_y(deg_to_rad(turn * rotate_speed * delta))


func _update_pan(delta: float) -> void:
	var input := Input.get_vector("cam_pan_left", "cam_pan_right", "cam_pan_forward", "cam_pan_back")
	if input == Vector2.ZERO and edge_pan_enabled and not _dragging:
		var viewport := get_viewport()
		input = CommandCameraMath.edge_pan_direction(
			viewport.get_mouse_position(), viewport.get_visible_rect().size, edge_margin)
	if input == Vector2.ZERO:
		return
	var speed := CommandCameraMath.pan_speed(pan_speed, _distance, reference_distance)
	var move := CommandCameraMath.pan_vector(input, rotation.y) * speed * delta
	global_position = CommandCameraMath.clamp_to_bounds(global_position + move, bounds)


func _update_zoom(delta: float) -> void:
	if is_equal_approx(_distance, _target_distance):
		return
	_distance = lerpf(_distance, _target_distance, clampf(zoom_smoothing * delta, 0.0, 1.0))
	if absf(_distance - _target_distance) < 0.01:
		_distance = _target_distance
	_apply_zoom()


func _apply_zoom() -> void:
	var ratio := CommandCameraMath.zoom_ratio(_distance, min_distance, max_distance)
	var pitch := CommandCameraMath.pitch_for_zoom(ratio, near_pitch, far_pitch)
	camera.position = CommandCameraMath.camera_offset(_distance, pitch)
	camera.rotation = Vector3(deg_to_rad(pitch), 0.0, 0.0)


func _set_active(active: bool) -> void:
	set_process(active)
	set_process_unhandled_input(active)
	if not active:
		_dragging = false


func _on_mode_changed(new_mode: int, _old_mode: int) -> void:
	var active := new_mode == ModeManager.Mode.COMMAND
	_set_active(active)
	if active:
		camera.make_current()


## Nach dem Zurückwechseln auf die zuletzt gesteuerte Einheit schauen.
func _on_unit_released(unit: Node3D) -> void:
	focus_on(unit.global_position)
