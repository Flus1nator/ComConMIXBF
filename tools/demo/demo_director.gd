extends Node
## Spielt eine Demo-Runde automatisch ab (für Gameplay-Videos und Rauchtests in der CI).
## Nutzt nur dieselben Wege wie ein Spieler: Auswahl, Befehle, ModeManager und
## Input-Aktionen. Gehört nicht zum Spiel (tools/ wird nicht exportiert).
##
## Ablauf: Kommandoansicht → Angriffsbefehl → Soldat übernehmen und kämpfen →
## mit V in den nächsten Soldaten wechseln → zurück in die Kommandoansicht → Sieg.

const END_TIME := 120.0

var main: Node3D
var _time: float = 0.0
var _phase: String = ""
var _caption: Label
var _log_left: float = 0.0
var _ended_at: float = -1.0
var _switched := false
var _released := false


func _ready() -> void:
	main = get_parent().get_node("Main")
	var camera: CommandCamera = main.get_node("CommandCamera")
	camera.edge_pan_enabled = false
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	_caption = Label.new()
	_caption.add_theme_font_size_override("font_size", 26)
	_caption.add_theme_color_override("font_outline_color", Color.BLACK)
	_caption.add_theme_constant_override("outline_size", 6)
	_caption.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 60)
	_caption.grow_horizontal = Control.GROW_DIRECTION_BOTH
	layer.add_child(_caption)
	GameEvents.match_ended.connect(_on_match_ended)
	print("[Demo] Start, Version %s" % ProjectSettings.get_setting("application/config/version"))


func _physics_process(delta: float) -> void:
	_time += delta
	_log_left -= delta
	if _log_left <= 0.0:
		_log_left = 2.0
		_log_status()
		if int(round(_time)) % 10 == 0:
			_log_units()
	if _ended_at >= 0.0:
		_release_inputs()
		if _time - _ended_at > 4.0:
			_finish()
		return
	if _time >= END_TIME:
		print("[Demo] Zeit abgelaufen ohne Sieger")
		_finish()
		return
	if _time < 3.0:
		_set_phase("Kommandoansicht: Truppe sammelt sich")
		_camera().focus_on(_centroid(Teams.Team.BLUE))
	elif _time < 14.0:
		if _phase != "Angriffsbefehl: alle blauen Soldaten zur roten Zone":
			_set_phase("Angriffsbefehl: alle blauen Soldaten zur roten Zone")
			_order_attack()
		_camera().focus_on(_centroid(Teams.Team.BLUE) + Vector3(0, 0, -12))
	elif _time < 44.0 and not _released:
		_direct_control()
	else:
		if not _released:
			_released = true
			_release_inputs()
			ModeManager.release()
			_order_attack()
		_set_phase("Kommandoansicht: die KI kämpft weiter")
		_camera().focus_on(_battle_focus())


func _direct_control() -> void:
	if not ModeManager.is_direct_mode() or not is_instance_valid(ModeManager.possessed_unit):
		var candidate := _front_unit()
		if candidate == null:
			return
		ModeManager.possess(candidate)
		_set_phase("Direktmodus: Soldat übernommen (F)")
		return
	if _time >= 30.0 and not _switched:
		_switched = true
		_release_inputs()
		main.switch_unit(1)
		_set_phase("Direktmodus: mit V in den nächsten Soldaten gewechselt")
		return
	var unit := ModeManager.possessed_unit as Unit
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var enemy := _visible_enemy(unit)
	var aim_point: Vector3
	if enemy != null:
		aim_point = enemy.global_position + Vector3.UP * 1.1
		if _phase.begins_with("Direktmodus: Soldat übernommen") or _phase.begins_with("Direktmodus: vorrücken") \
				or _phase.begins_with("Direktmodus: mit V"):
			_set_phase("Direktmodus: Feind in Sicht, Feuer!")
	else:
		aim_point = _next_path_point(unit) + Vector3.UP * 1.6
		if not _phase.begins_with("Direktmodus: mit V") or _time > 33.0:
			_set_phase("Direktmodus: vorrücken")
	var aligned := _aim_at(unit, aim_point)
	if enemy != null:
		Input.action_release("move_forward")
		if aligned:
			Input.action_press("fire")
		else:
			Input.action_release("fire")
	else:
		Input.action_release("fire")
		Input.action_press("move_forward")


## Nächster Wegpunkt vom übernommenen Soldaten Richtung rote Zone (über das Navmesh,
## damit der Soldat nicht in den Hügel läuft).
func _next_path_point(unit: Unit) -> Vector3:
	var map: TestMap = main.get_node("TestMap")
	var target := map.get_start_zone_center(Teams.Team.RED)
	var nav_map := map.navigation_region.get_navigation_map()
	var path := NavigationServer3D.map_get_path(nav_map, unit.global_position, target, true)
	for point in path:
		if Vector2(point.x - unit.global_position.x, point.z - unit.global_position.z).length() > 2.0:
			return point
	return target


## Dreht die Spielersteuerung wie mit der Maus Richtung Ziel. true = Ziel liegt im Fadenkreuz.
func _aim_at(unit: Unit, point: Vector3) -> bool:
	var pc := ModeManager.player_controller
	var to := point - unit.get_eye_position()
	var desired_yaw := atan2(-to.x, -to.z)
	var desired_pitch := TargetSelection.pitch_to(unit.get_eye_position(), point)
	var d_yaw := wrapf(desired_yaw - pc.get_yaw(), -PI, PI)
	var d_pitch := desired_pitch - pc.get_pitch()
	# Begrenzte „Mausbewegung“ pro Frame, damit es wie ein Mensch aussieht.
	var max_step := deg_to_rad(6.0)
	d_yaw = clampf(d_yaw, -max_step, max_step)
	d_pitch = clampf(d_pitch, -max_step, max_step)
	pc.apply_look_delta(Vector2(-rad_to_deg(d_yaw), -rad_to_deg(d_pitch)) / pc.mouse_sensitivity)
	return absf(wrapf(desired_yaw - pc.get_yaw(), -PI, PI)) < deg_to_rad(2.0)


func _visible_enemy(unit: Unit) -> Unit:
	var best: Unit = null
	var best_distance := 70.0
	for node in get_tree().get_nodes_in_group("units"):
		var other := node as Unit
		if other == null or not other.is_alive() or not unit.is_enemy_of(other):
			continue
		var distance := unit.global_position.distance_to(other.global_position)
		if distance >= best_distance:
			continue
		var query := PhysicsRayQueryParameters3D.create(unit.get_eye_position(), other.global_position + Vector3.UP * 1.1)
		query.exclude = [unit.get_rid()]
		var hit := unit.get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty() or hit["collider"] == other:
			best = other
			best_distance = distance
	return best


func _order_attack() -> void:
	var blue: Array = main.get_team_units(Teams.Team.BLUE)
	main.selection.select_units(blue)
	var target: Vector3 = main.get_node("TestMap").get_start_zone_center(Teams.Team.RED)
	main.orders.order_move(blue, target)


func _front_unit() -> Unit:
	var best: Unit = null
	for unit: Unit in main.get_team_units(Teams.Team.BLUE):
		if unit.is_alive() and (best == null or unit.global_position.z < best.global_position.z):
			best = unit
	return best


func _centroid(team: Teams.Team) -> Vector3:
	var units: Array = main.get_team_units(team)
	if units.is_empty():
		return Vector3.ZERO
	var sum := Vector3.ZERO
	for unit: Unit in units:
		sum += unit.global_position
	return sum / units.size()


func _battle_focus() -> Vector3:
	var blue: Array = main.get_team_units(Teams.Team.BLUE)
	var red: Array = main.get_team_units(Teams.Team.RED)
	if blue.is_empty():
		return _centroid(Teams.Team.RED)
	if red.is_empty():
		return _centroid(Teams.Team.BLUE)
	return (_centroid(Teams.Team.BLUE) + _centroid(Teams.Team.RED)) * 0.5


func _camera() -> CommandCamera:
	return main.get_node("CommandCamera")


func _set_phase(text: String) -> void:
	if text == _phase:
		return
	_phase = text
	_caption.text = "Demo · " + text
	print("[Demo] %5.1fs %s" % [_time, text])


func _log_status() -> void:
	var possessed := ModeManager.possessed_unit as Unit
	var hp := "-" if possessed == null or not is_instance_valid(possessed) else str(ceili(possessed.health.current_health))
	var ammo := "-"
	if possessed != null and is_instance_valid(possessed) and possessed.weapon != null:
		ammo = str(possessed.weapon.state.ammo)
	print("[Demo] %5.1fs Modus=%s Blau=%d Rot=%d Spieler-LP=%s Munition=%s FPS=%d" % [_time,
		ModeManager.mode_name(ModeManager.mode), main.get_team_units(Teams.Team.BLUE).size(),
		main.get_team_units(Teams.Team.RED).size(), hp, ammo, Engine.get_frames_per_second()])


## Ausführliche Lage je Einheit (Position, Zustand, Ziel), alle 10 s im Log.
func _log_units() -> void:
	for node in get_tree().get_nodes_in_group("units"):
		var unit := node as Unit
		if unit == null:
			continue
		var ai := unit.ai_controller as AIController
		var state := "Spieler" if ModeManager.possessed_unit == unit else "?"
		var target := "-"
		if ai != null and ai.is_active():
			state = ["IDLE", "MOVE", "ATTACK"][ai.state]
			if ai.target != null and is_instance_valid(ai.target):
				target = "%s (%.0f m, Sicht=%s)" % [ai.target.name,
					unit.global_position.distance_to(ai.target.global_position), ai.has_line_of_sight(ai.target)]
		print("[Demo]     %s pos=(%.0f, %.1f, %.0f) LP=%d %s Ziel=%s Munition=%s" % [unit.name,
			unit.global_position.x, unit.global_position.y, unit.global_position.z,
			ceili(unit.health.current_health), state, target,
			"-" if unit.weapon == null else str(unit.weapon.state.ammo)])


func _release_inputs() -> void:
	for action: String in ["fire", "move_forward"]:
		Input.action_release(action)


func _on_match_ended(winning_team: int) -> void:
	_ended_at = _time
	_set_phase(MatchRules.result_text(winning_team))
	print("[Demo] Partie entschieden nach %.1fs, Sieger: %s" % [_time, Teams.name_of(winning_team)])


func _finish() -> void:
	_log_status()
	print("[Demo] Ende")
	get_tree().quit()
