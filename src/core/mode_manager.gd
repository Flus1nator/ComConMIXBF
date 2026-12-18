extends Node
## Autoload "ModeManager": verwaltet den Spielmodus (Architekturregeln 3 und 5).
##
## COMMAND = Kommandoansicht (RTS), DIRECT = eine Einheit wird selbst gesteuert.
## Nur der ModeManager wechselt den Modus. UI, Kamera und Eingabe reagieren auf
## das Signal mode_changed.
##
## Übernehmen einer Unit: KI-Controller aus, der eine PlayerController des
## ModeManagers an, Kameraflug in die Ego-Kamera. Zurückwechseln macht das
## rückgängig; die KI nimmt ihren laufenden Befehl wieder auf.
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
## Im Direktmodus wurde „nächste/vorige Einheit“ gedrückt (+1 / -1). Wer die
## Einheiten kennt (die Hauptszene), wählt das Ziel und ruft possess() auf.
signal switch_unit_requested(direction: int)
## Die Einheit wurde abgegeben (Kommandokamera fokussiert sie).
signal unit_released(unit: Node3D)

## Höchstabstand (m) zum Einsteigen in ein Fahrzeug.
const ENTER_DISTANCE := 6.0

## Dauer des Kameraflugs in Sekunden (0 = sofort umschalten).
@export var transition_duration: float = 0.45

var mode: Mode = Mode.COMMAND
var possessed_unit: Node3D = null
## Die eine Spielersteuerung, die beim Übernehmen an die Einheit geht.
var player_controller: PlayerController


func _ready() -> void:
	player_controller = PlayerController.new()
	player_controller.name = "PlayerController"
	add_child(player_controller)
	player_controller.interact_requested.connect(interact)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("possess") and mode == Mode.COMMAND:
		possess_requested.emit()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("release") and mode == Mode.DIRECT:
		release()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("next_unit") and mode == Mode.DIRECT:
		switch_unit_requested.emit(1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("prev_unit") and mode == Mode.DIRECT:
		switch_unit_requested.emit(-1)
		get_viewport().set_input_as_handled()


## Übernimmt die Einheit und wechselt in den Direktmodus.
## Ein Wechsel direkt von Einheit zu Einheit ist erlaubt. Gibt false zurück,
## wenn die Einheit ungültig ist. fly = false: ohne Kameraflug (der Aufrufer fliegt selbst).
func possess(unit: Node3D, fly: bool = true) -> bool:
	if unit == null or not is_instance_valid(unit) or not unit.is_inside_tree():
		push_warning("ModeManager.possess: ungültige Einheit")
		return false
	if unit is Unit and not (unit as Unit).is_alive():
		push_warning("ModeManager.possess: Einheit ist tot")
		return false
	if unit is Unit and not (unit as Unit).can_be_possessed():
		print("[ModeManager] %s hat keine Besatzung und kann nicht übernommen werden" % unit.name)
		return false
	if unit == possessed_unit:
		return true

	var from: Variant = _current_camera_transform()
	_release_control()
	possessed_unit = unit
	possessed_unit.tree_exiting.connect(_on_possessed_unit_tree_exiting)
	if unit is Unit:
		var u := unit as Unit
		if u.ai_controller != null and u.ai_controller.is_active():
			u.ai_controller.deactivate()
		player_controller.activate(u)
	possessed_unit_changed.emit(possessed_unit)
	_set_mode(Mode.DIRECT)
	if fly:
		_fly_from(from)
	return true


## Gibt die übernommene Einheit ab und kehrt in die Kommandoansicht zurück.
func release() -> void:
	if possessed_unit == null:
		_set_mode(Mode.COMMAND)
		return
	var from: Variant = _current_camera_transform()
	var old := possessed_unit
	_release_control()
	possessed_unit = null
	possessed_unit_changed.emit(null)
	if is_instance_valid(old):
		unit_released.emit(old)
	_set_mode(Mode.COMMAND)
	_fly_from(from)


## Taste `interact` im Direktmodus: aus dem Fahrzeug aussteigen oder in ein nahes leeres eigenes einsteigen.
func interact() -> bool:
	if mode != Mode.DIRECT or not is_instance_valid(possessed_unit):
		return false
	if possessed_unit is Tank:
		return exit_vehicle(possessed_unit as Tank) != null
	var vehicle := find_enterable_vehicle(possessed_unit as Unit)
	return vehicle != null and enter_vehicle(possessed_unit as Unit, vehicle)


## Nächstes leeres eigenes Fahrzeug in Reichweite von `soldier` (oder null).
func find_enterable_vehicle(soldier: Unit) -> Tank:
	if soldier == null or not soldier.is_inside_tree():
		return null
	var best: Tank = null
	var best_distance := ENTER_DISTANCE
	for node in soldier.get_tree().get_nodes_in_group("units"):
		var tank := node as Tank
		if tank == null or not tank.can_board(soldier):
			continue
		var distance := tank.global_position.distance_to(soldier.global_position)
		if distance <= best_distance:
			best = tank
			best_distance = distance
	return best


## Der übernommene Soldat steigt in `vehicle` ein; der Spieler steuert danach das Fahrzeug.
func enter_vehicle(soldier: Unit, vehicle: Tank) -> bool:
	if vehicle == null or not vehicle.can_board(soldier) or not soldier.is_inside_tree():
		return false
	var from: Variant = _current_camera_transform()
	if possessed_unit == soldier:
		_release_control()
		possessed_unit = null
	if soldier.ai_controller != null and soldier.ai_controller.is_active():
		soldier.ai_controller.deactivate()
	soldier.clear_intents()
	soldier.set_selected(false)
	soldier.get_parent().remove_child(soldier)
	vehicle.board(soldier)
	print("[ModeManager] %s steigt in %s ein" % [soldier.name, vehicle.name])
	# Die Ego-Kamera des Soldaten ist mit ihm verschwunden: genau ein Flug, von seiner letzten Sicht aus.
	var ok := possess(vehicle, false)
	_fly_from(from)
	return ok


## Die Besatzung von `vehicle` steigt aus; der Spieler steuert danach den Soldaten. Gibt ihn zurück.
func exit_vehicle(vehicle: Tank) -> Unit:
	if vehicle == null or not vehicle.has_crew or not vehicle.is_inside_tree():
		return null
	var soldier := vehicle.disembark()
	if soldier == null:
		return null
	if not String(soldier.name).contains("_"):
		soldier.name = "%s_Besatzung" % vehicle.name
	soldier.transform = Transform3D(vehicle.global_basis.orthonormalized(), vehicle.get_exit_position())
	vehicle.get_parent().add_child(soldier, true)
	print("[ModeManager] %s steigt aus %s aus" % [soldier.name, vehicle.name])
	if possessed_unit == vehicle:
		possess(soldier)
	elif soldier.ai_controller != null and not soldier.ai_controller.is_active():
		soldier.ai_controller.activate(soldier)
	return soldier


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


## Gibt die Steuerung der aktuellen Einheit an ihre KI zurück (ohne Moduswechsel).
func _release_control() -> void:
	if possessed_unit == null or not is_instance_valid(possessed_unit):
		return
	_disconnect_possessed()
	if possessed_unit is Unit:
		var u := possessed_unit as Unit
		if player_controller.unit == u:
			player_controller.deactivate()
		var alive := u.is_alive() and not u.is_queued_for_deletion()
		if alive and u.has_operator() and u.ai_controller != null and not u.ai_controller.is_active():
			u.ai_controller.activate(u)


func _current_camera_transform() -> Variant:
	if not is_inside_tree():
		return null
	var camera := get_viewport().get_camera_3d()
	return null if camera == null else camera.global_transform


func _fly_from(from: Variant) -> void:
	if from == null or transition_duration <= 0.0:
		return
	CameraTransition.fly(from, get_viewport().get_camera_3d(), transition_duration)


func _disconnect_possessed() -> void:
	if possessed_unit != null and is_instance_valid(possessed_unit):
		if possessed_unit.tree_exiting.is_connected(_on_possessed_unit_tree_exiting):
			possessed_unit.tree_exiting.disconnect(_on_possessed_unit_tree_exiting)


## Einheit verschwindet (gestorben/entfernt): automatisch zurück in die Kommandoansicht.
func _on_possessed_unit_tree_exiting() -> void:
	release()
