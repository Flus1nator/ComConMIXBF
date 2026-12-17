extends Node3D
## Einstiegsszene: Testkarte mit Kommandokamera.
## Wird in Phase 1 schrittweise erweitert (siehe docs/ROADMAP.md).

## Platzhalter-Ziel für "possess", bis es Auswahl (AP 1.7) und Soldaten (AP 1.6) gibt.
@onready var _dummy_unit: Node3D = $DummyUnit
@onready var _mode_label: Label = $Hud/ModeLabel


func _ready() -> void:
	print("[Main] Testkarte geladen (Godot %s)" % Engine.get_version_info().string)
	ModeManager.possess_requested.connect(_on_possess_requested)
	ModeManager.mode_changed.connect(_on_mode_changed)
	_update_mode_label(ModeManager.mode)


func _on_possess_requested() -> void:
	ModeManager.possess(_dummy_unit)


func _on_mode_changed(new_mode: int, _old_mode: int) -> void:
	_update_mode_label(new_mode)


func _update_mode_label(mode: int) -> void:
	var hint := "F: Übernehmen" if mode == ModeManager.Mode.COMMAND else "Tab: Kommandoansicht"
	_mode_label.text = "Modus: %s   (%s)" % [ModeManager.mode_name(mode), hint]
