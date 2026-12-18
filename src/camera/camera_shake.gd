class_name CameraShake
extends Node
## Kamerawackeln bei Explosionen (AP 4.11). Verschiebt nur h_offset/v_offset der aktiven Kamera, damit
## Kamerasteuerung und Übergänge unberührt bleiben. Reine Darstellung, hört auf `GameEvents.explosion_happened`.

## Größte Verschiebung in Metern bei vollem Wackeln.
@export var max_offset: float = 0.35
## Abbau pro Sekunde.
@export var decay: float = 1.6

var trauma: float = 0.0
var _time: float = 0.0
var _camera: Camera3D
var _noise := FastNoiseLite.new()


func _ready() -> void:
	_noise.frequency = 2.5
	GameEvents.explosion_happened.connect(_on_explosion)


## Fügt Wackeln hinzu (0–1, wird begrenzt).
func add_trauma(amount: float) -> void:
	trauma = clampf(trauma + amount, 0.0, 1.0)


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d() if get_viewport() != null else null
	if camera != _camera:
		_reset_camera()
		_camera = camera
	if _camera == null or trauma <= 0.0:
		return
	_time += delta
	var amount := trauma * trauma * max_offset
	_camera.h_offset = _noise.get_noise_2d(_time * 40.0, 0.0) * amount
	_camera.v_offset = _noise.get_noise_2d(0.0, _time * 40.0) * amount
	trauma = maxf(trauma - decay * delta, 0.0)
	if trauma <= 0.0:
		_reset_camera()


func _reset_camera() -> void:
	if is_instance_valid(_camera):
		_camera.h_offset = 0.0
		_camera.v_offset = 0.0


func _on_explosion(point: Vector3, radius: float) -> void:
	var camera := get_viewport().get_camera_3d() if get_viewport() != null else null
	if camera == null:
		return
	add_trauma(WeaponEffects.shake_strength(camera.global_position.distance_to(point), radius))
