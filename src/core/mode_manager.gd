extends Node
## Autoload "ModeManager": verwaltet den Spielmodus (Architekturregeln 3 und 5).
##
## COMMAND = Kommandoansicht (RTS), DIRECT = eine Einheit wird selbst gesteuert.
## Nur der ModeManager wechselt den Modus. UI, Kamera und Eingabe reagieren auf
## das Signal mode_changed. Das Tauschen der Controller (KI <-> Spieler) und die
## Kamerafahrt kommen in AP 1.10 hinzu.
##
## Kein class_name, damit es keinen Namenskonflikt mit dem Autoload gibt. In Tests:
## preload("res://src/core/mode_manager.gd").new()

enum Mode { COMMAND, DIRECT }

## Der Modus hat gewechselt.
signal mode_changed(new_mode: Mode, old_mode: Mode)
## Die Taste "possess" wurde in der Kommandoansicht gedrückt. Wer eine passende
## Einheit kennt (Auswahl, ab AP 1.7), antwortet mit possess(unit).
signal possess_requested
## Die übernommene Einheit hat sich geändert (null = keine).
signal possessed_unit_changed(unit: Node3D)

var mode: Mode = Mode.COMMAND
var possessed_unit: Node3D = null


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("possess") and mode == Mode.COMMAND:
		possess_requested.emit()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("release") and mode == Mode.DIRECT:
		release()
		get_viewport().set_input_as_handled()


## Übernimmt die Einheit und wechselt in den Direktmodus.
## Ein Wechsel direkt von Einheit zu Einheit ist erlaubt. Gibt false zurück,
## wenn die Einheit ungültig ist.
func possess(unit: Node3D) -> bool:
	if unit == null or not is_instance_valid(unit) or not unit.is_inside_tree():
		push_warning("ModeManager.possess: ungültige Einheit")
		return false
	if unit == possessed_unit:
		return true

	_disconnect_possessed()
	possessed_unit = unit
	possessed_unit.tree_exiting.connect(_on_possessed_unit_tree_exiting)
	possessed_unit_changed.emit(possessed_unit)
	_set_mode(Mode.DIRECT)
	return true


## Gibt die übernommene Einheit ab und kehrt in die Kommandoansicht zurück.
func release() -> void:
	if possessed_unit != null:
		_disconnect_possessed()
		possessed_unit = null
		possessed_unit_changed.emit(null)
	_set_mode(Mode.COMMAND)


func is_command_mode() -> bool:
	return mode == Mode.COMMAND


func is_direct_mode() -> bool:
	return mode == Mode.DIRECT


## Lesbarer Name eines Modus (für Log und HUD).
func mode_name(value: int) -> String:
	return "Kommando" if value == Mode.COMMAND else "Direkt"


func _set_mode(new_mode: Mode) -> void:
	if new_mode == mode:
		return
	var old_mode := mode
	mode = new_mode
	print("[ModeManager] %s -> %s" % [mode_name(old_mode), mode_name(new_mode)])
	mode_changed.emit(new_mode, old_mode)


func _disconnect_possessed() -> void:
	if possessed_unit != null and is_instance_valid(possessed_unit):
		if possessed_unit.tree_exiting.is_connected(_on_possessed_unit_tree_exiting):
			possessed_unit.tree_exiting.disconnect(_on_possessed_unit_tree_exiting)


## Einheit verschwindet (gestorben/entfernt): automatisch zurück in die Kommandoansicht.
func _on_possessed_unit_tree_exiting() -> void:
	release()
