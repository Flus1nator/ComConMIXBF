extends Node3D
## Einstiegsszene: leere Testkarte mit Kommandokamera.
## Wird in Phase 1 schrittweise um Kamera-, Einheiten- und Modus-Logik erweitert
## (siehe docs/ROADMAP.md).


func _ready() -> void:
	print("[Main] Testkarte geladen (Godot %s)" % Engine.get_version_info().string)
