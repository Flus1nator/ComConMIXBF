extends SceneTree
## Headless-Rauchtest: lädt die Hauptszene, lässt einige Frames laufen und
## beendet sich mit Exit-Code 0 (ok) oder 1 (Fehler). Braucht kein GUT.
##
## Aufruf (aus dem Projektordner):
##   godot --headless --path . -s res://tests/smoke/smoke_main_scene.gd

const MAIN_SCENE := "res://src/main/main.tscn"
const FRAMES_TO_RUN := 10


func _initialize() -> void:
	var packed := load(MAIN_SCENE) as PackedScene
	if packed == null:
		push_error("SMOKE FAIL: %s konnte nicht geladen werden" % MAIN_SCENE)
		quit(1)
		return

	var instance := packed.instantiate()
	if instance == null:
		push_error("SMOKE FAIL: %s konnte nicht instanziiert werden" % MAIN_SCENE)
		quit(1)
		return

	root.add_child(instance)
	for _i in FRAMES_TO_RUN:
		await process_frame

	print("SMOKE OK: %s läuft" % MAIN_SCENE)
	quit(0)
