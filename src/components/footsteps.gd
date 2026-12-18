class_name Footsteps
extends Node3D
## Schritte von Soldaten (AP 4.13): Takt nach Tempo, nur am Boden. Reine Darstellung.

const SOUND := &"footstep"
const STRIDE := 1.6

var _distance: float = 0.0
var _unit: Unit


## Wie viele Schritte auf `distance` Metern fallen.
static func steps_for(distance: float, stride: float = STRIDE) -> int:
	return floori(distance / stride)


func _ready() -> void:
	_unit = get_parent() as Unit


func _physics_process(delta: float) -> void:
	if _unit == null or not _unit.is_on_floor():
		return
	var speed := Vector3(_unit.velocity.x, 0.0, _unit.velocity.z).length()
	if speed < 0.5:
		return
	_distance += speed * delta
	if steps_for(_distance) > 0:
		_distance = 0.0
		Sfx.play_3d(self, SOUND, _unit.global_position, -6.0)
