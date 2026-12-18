extends Node
## Autoload „Audio“ (AP 4.12): spielt Geräusche aus der SoundLibrary ab.
##
## 3D-Geräusche hängen an der aktuellen Szene und räumen sich nach dem Abspielen selbst auf. Je Geräusch gibt
## es eine Stimmengrenze, damit Dauerfeuer nicht übersteuert. Musik läuft auf einem eigenen Spieler und
## blendet über. Fehlende Dateien machen nichts kaputt, das Geräusch bleibt dann still.

const LIBRARY_PATH := "res://src/data/audio/sound_library.tres"
const MUSIC_FADE := 1.5

var library: SoundLibrary
var rng := RandomNumberGenerator.new()

var _streams: Dictionary = {}
var _voices: Dictionary = {}
var _music: AudioStreamPlayer
var _music_id: StringName = &""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	rng.randomize()
	if ResourceLoader.exists(LIBRARY_PATH):
		library = load(LIBRARY_PATH) as SoundLibrary
	_music = AudioStreamPlayer.new()
	_music.name = "Music"
	_music.bus = &"Music"
	add_child(_music)


## Zufällige Tonhöhe um 1.0 mit ± `variance`.
static func pick_pitch(generator: RandomNumberGenerator, variance: float) -> float:
	return 1.0 + generator.randf_range(-variance, variance)


## Hat das Geräusch eine abspielbare Datei?
func has_sound(id: StringName) -> bool:
	return not _variants(id).is_empty()


## Spielt ein Geräusch an einer Weltposition. Gibt den Spieler zurück oder null (unbekannt, Grenze erreicht).
func play_3d(id: StringName, position: Vector3, volume_offset_db: float = 0.0) -> AudioStreamPlayer3D:
	var entry := _entry(id)
	var stream := _pick(id)
	if entry == null or stream == null or active_voices(id) >= entry.max_voices:
		return null
	var holder := _holder()
	if holder == null:
		return null
	var player := make_player_3d(id)
	player.volume_db += volume_offset_db
	holder.add_child(player)
	player.global_position = position
	player.finished.connect(player.queue_free)
	player.play()
	return player


## Spielt ein Geräusch ohne Position (Oberfläche, Funk).
func play_ui(id: StringName) -> AudioStreamPlayer:
	var entry := _entry(id)
	var stream := _pick(id)
	if entry == null or stream == null or active_voices(id) >= entry.max_voices:
		return null
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.bus = entry.bus
	player.volume_db = entry.volume_db
	player.pitch_scale = pick_pitch(rng, entry.pitch_variance)
	add_child(player)
	_track(id, player)
	player.finished.connect(player.queue_free)
	player.play()
	return player


## Erzeugt einen (noch nicht eingehängten) 3D-Spieler für ein Geräusch, z. B. als Motorschleife.
func make_player_3d(id: StringName) -> AudioStreamPlayer3D:
	var entry := _entry(id)
	var player := AudioStreamPlayer3D.new()
	player.name = "Sound_%s" % id
	if entry == null:
		return player
	player.stream = _pick(id)
	player.bus = entry.bus
	player.volume_db = entry.volume_db
	player.max_distance = entry.max_distance
	player.unit_size = maxf(entry.max_distance / 12.0, 2.0)
	player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	player.pitch_scale = pick_pitch(rng, entry.pitch_variance)
	player.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_PHYSICS_STEP if entry.loop \
		else AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
	_track(id, player)
	return player


## Laufende Wiedergaben eines Geräuschs.
func active_voices(id: StringName) -> int:
	var list: Array = _voices.get(id, [])
	var alive: Array = list.filter(func(p: Variant) -> bool: return is_instance_valid(p) and not (p as Node).is_queued_for_deletion())
	_voices[id] = alive
	return alive.size()


## Startet ein Musikstück (Schleife) mit Überblendung; gleiches Stück läuft weiter.
func play_music(id: StringName) -> void:
	if id == _music_id and _music.playing:
		return
	var stream := _pick(id)
	_music_id = id
	if stream == null:
		_music.stop()
		return
	var entry := _entry(id)
	_music.stream = stream
	_music.volume_db = -40.0
	_music.play()
	var tween := create_tween()
	tween.tween_property(_music, "volume_db", entry.volume_db, MUSIC_FADE)


## Blendet die Musik aus.
func stop_music() -> void:
	_music_id = &""
	if not _music.playing:
		return
	var tween := create_tween()
	tween.tween_property(_music, "volume_db", -40.0, MUSIC_FADE)
	tween.tween_callback(_music.stop)


## Aktuelles Musikstück (leer = keins).
func current_music() -> StringName:
	return _music_id


func _entry(id: StringName) -> SoundEntry:
	return library.find(id) if library != null else null


func _variants(id: StringName) -> Array[AudioStream]:
	if _streams.has(id):
		return _streams[id]
	var result: Array[AudioStream] = []
	var entry := _entry(id)
	if entry != null:
		for path in entry.paths:
			if not ResourceLoader.exists(path):
				continue
			var stream := load(path) as AudioStream
			if stream == null:
				continue
			if entry.loop:
				_set_loop(stream)
			result.append(stream)
	_streams[id] = result
	return result


func _pick(id: StringName) -> AudioStream:
	var variants := _variants(id)
	if variants.is_empty():
		return null
	return variants[rng.randi_range(0, variants.size() - 1)]


func _track(id: StringName, player: Node) -> void:
	var list: Array = _voices.get(id, [])
	list.append(player)
	_voices[id] = list


func _holder() -> Node:
	var tree := get_tree()
	if tree == null:
		return null
	return tree.current_scene if tree.current_scene != null else tree.root


static func _set_loop(stream: AudioStream) -> void:
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	elif stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = int(wav.get_length() * wav.mix_rate)
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
