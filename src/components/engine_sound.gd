class_name EngineSound
extends Node3D
## Motor-, Ketten- oder Rotorgeräusch als Schleife (AP 4.13). Tonhöhe und Lautstärke steigen mit dem Tempo
## der Einheit. Reine Darstellung; wird von `Unit` angelegt, wenn `UnitData.engine_sound` gesetzt ist.

const IDLE_PITCH := 0.8
const MAX_PITCH := 1.35
const IDLE_VOLUME_DB := -8.0

var sound_id: StringName
var top_speed: float = 10.0
var _player: AudioStreamPlayer3D
var _unit: Unit


## Tonhöhe bei `speed` (m/s) und Höchsttempo `top`.
static func pitch_for(speed: float, top: float) -> float:
	var ratio := clampf(speed / maxf(top, 0.1), 0.0, 1.0)
	return lerpf(IDLE_PITCH, MAX_PITCH, ratio)


## Lautstärkeanhebung (dB) bei `speed`.
static func volume_for(speed: float, top: float) -> float:
	var ratio := clampf(speed / maxf(top, 0.1), 0.0, 1.0)
	return lerpf(IDLE_VOLUME_DB, 0.0, ratio)


func _ready() -> void:
	_unit = get_parent() as Unit
	var audio := Sfx.service(self)
	if audio == null or not audio.call("has_sound", sound_id):
		set_process(false)
		return
	_player = audio.call("make_player_3d", sound_id) as AudioStreamPlayer3D
	add_child(_player)
	_player.play()


func _process(_delta: float) -> void:
	if _player == null or _unit == null:
		return
	if not _unit.is_alive():
		_player.stop()
		set_process(false)
		return
	var speed := Vector3(_unit.velocity.x, 0.0, _unit.velocity.z).length()
	_player.pitch_scale = pitch_for(speed, top_speed)
	_player.volume_db = volume_for(speed, top_speed)
