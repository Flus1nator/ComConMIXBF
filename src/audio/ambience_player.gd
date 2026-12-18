class_name AmbiencePlayer
extends Node
## Umgebungsgeräusch und Musik einer Szene (AP 4.14): startet die Ambiente-Schleife auf dem Bus „Ambience“
## und das Musikstück über den Autoload „Audio“. Bei Partieende wechselt die Musik.

@export var ambience_id: StringName = &"ambience_field"
@export var music_id: StringName = &"music_match"
@export var victory_music_id: StringName = &"music_victory"
@export var defeat_music_id: StringName = &"music_defeat"

var _ambience: AudioStreamPlayer


func _ready() -> void:
	var audio := Sfx.service(self)
	if audio == null:
		return
	if audio.call("has_sound", ambience_id):
		var player := audio.call("make_player_3d", ambience_id) as AudioStreamPlayer3D
		# Ambiente ohne Ort: als normaler Spieler mit gleichem Stream und Bus.
		_ambience = AudioStreamPlayer.new()
		_ambience.name = "Ambience"
		_ambience.stream = player.stream
		_ambience.bus = player.bus
		_ambience.volume_db = player.volume_db
		player.free()
		add_child(_ambience)
		_ambience.play()
	if music_id != &"":
		audio.call("play_music", music_id)
	if has_node("/root/GameEvents"):
		GameEvents.match_ended.connect(_on_match_ended)


## Musikstück nach Partieende.
func end_music_for(winning_team: int) -> StringName:
	return victory_music_id if winning_team == Teams.PLAYER_TEAM else defeat_music_id


func _on_match_ended(winning_team: int) -> void:
	var audio := Sfx.service(self)
	if audio != null:
		audio.call("play_music", end_music_for(winning_team))
