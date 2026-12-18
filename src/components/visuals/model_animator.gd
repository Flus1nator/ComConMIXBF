class_name ModelAnimator
extends Node
## Spielt die Laufanimation eines Figurenmodells passend zum Tempo (AP 4.7). Steht die Einheit, hält die Figur
## in der Grundhaltung an. Reine Darstellung.

## Tempo (m/s), bei dem die Animation in Originalgeschwindigkeit läuft.
const REFERENCE_SPEED := 4.0
const MIN_SPEED := 0.4

var _player: AnimationPlayer
var _animation: StringName
var _unit: Unit


## Abspieltempo der Laufanimation bei `speed` (0 = anhalten).
static func playback_scale(speed: float) -> float:
	if speed < MIN_SPEED:
		return 0.0
	return clampf(speed / REFERENCE_SPEED, 0.5, 2.0)


func _ready() -> void:
	_unit = get_parent() as Unit
	var model := _unit.get_node_or_null("Model") if _unit != null else null
	_player = _find_player(model) if model != null else null
	if _player == null or _player.get_animation_list().is_empty():
		set_physics_process(false)
		return
	_animation = _player.get_animation_list()[0]
	var animation := _player.get_animation(_animation)
	animation.loop_mode = Animation.LOOP_LINEAR
	_player.play(_animation)
	_player.speed_scale = 0.0


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(_unit):
		return
	var speed := Vector3(_unit.velocity.x, 0.0, _unit.velocity.z).length()
	var scale := playback_scale(speed)
	_player.speed_scale = scale
	if scale <= 0.0 and _player.current_animation_position > 0.0:
		_player.seek(0.0, true)


static func _find_player(root: Node) -> AnimationPlayer:
	if root is AnimationPlayer:
		return root
	for child in root.get_children():
		var found := _find_player(child)
		if found != null:
			return found
	return null
