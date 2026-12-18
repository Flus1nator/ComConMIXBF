extends Node
## Spielt eine Demo-Runde automatisch ab (für Gameplay-Videos und Rauchtests in der CI).
## Nutzt nur dieselben Wege wie ein Spieler: Auswahl, Befehle, Bauleiste, ModeManager und
## Input-Aktionen. Gehört nicht zum Spiel (tools/ wird nicht exportiert).
##
## Ablauf (Phase 2): Basis im Nebel → Fabrik platzieren → Soldaten in der Kaserne bestellen →
## Nachschubpunkte einnehmen → Panzer übernehmen und fahren → aus- und wieder einsteigen →
## Panzer aus der Fabrik → Kommandoansicht, Angriff auf das rote HQ → Sieg.

const END_TIME := 240.0
const FactoryData := preload("res://src/data/buildings/factory.tres")
const FACTORY_SITE := Vector3(34, 0, 84)

var main: Node3D
var _time: float = 0.0
var _phase: String = ""
var _caption: Label
var _log_left: float = 0.0
var _ended_at: float = -1.0
var _done: Dictionary = {}
var _fire_pressed := false
## Einheiten, die schon den Angriffsbefehl aufs rote HQ haben (Instanz-IDs).
var _attackers: Dictionary = {}
var _reorder_left: float = 0.0
## Festfahren erkennen: wie ein Spieler kurz zurücksetzen und einlenken.
var _stuck_time: float = 0.0
var _reverse_left: float = 0.0
var _last_tank_pos := Vector3.ZERO


func _enter_tree() -> void:
	# Vor Main._ready: leichter Gegner, damit die Demo in wenigen Minuten entschieden ist.
	MatchSettings.difficulty = MatchSettings.Difficulty.EASY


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
	# Mehr Startnachschub für Blau und kein Vorrat für Rot, damit Fabrik, Nachschub an Soldaten
	# und Panzern und ein Sieg in die Aufnahme passen.
	main.economy.get_team(Teams.Team.BLUE).supply += 3000.0
	main.economy.get_team(Teams.Team.RED).supply = 0.0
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
		if _time - _ended_at > 5.0:
			_finish()
		return
	if _time >= 9.0:
		_keep_producing()
	if _time >= END_TIME:
		print("[Demo] Zeit abgelaufen ohne Sieger")
		_finish()
		return
	if _time < 3.0:
		_set_phase("Kommandoansicht: eigene Basis, ringsum Nebel des Krieges")
		_camera().focus_on(Vector3(5, 0, 82))
	elif _time < 6.0:
		_once("hq", func() -> void:
			main.selection.select_building(_map().get_headquarters(Teams.Team.BLUE))
			_set_phase("HQ ausgewählt: Fabrik bauen"))
		_camera().focus_on(Vector3(15, 0, 84))
	elif _time < 9.0:
		_once("factory", func() -> void:
			var site := Transform3D(BuildingPlacer.facing_basis(Teams.Team.BLUE), FACTORY_SITE)
			var factory: Building = main.place_building(FactoryData, Teams.Team.BLUE, site)
			if factory != null:
				main.selection.select_building(factory)
			_set_phase("Fabrik platziert: Bauzeit 30 s"))
	elif _time < 12.0:
		_once("barracks", func() -> void:
			var barracks := _blue_barracks()
			if barracks != null:
				main.selection.select_building(barracks)
				for _i in 3:
					barracks.get_production().order_unit(barracks.get_production().options[0])
			_set_phase("Kaserne: drei Soldaten bestellt"))
		_camera().focus_on(Vector3(-15, 0, 86))
	elif _time < 16.0:
		_once("capture", func() -> void:
			var soldiers := _blue_soldiers()
			var points := _map().get_supply_points()
			main.selection.select_units(soldiers)
			main.orders.order_move(soldiers, points[0].global_position)
			_set_phase("Soldaten nehmen gemeinsam den Nachschubpunkt West ein"))
		_camera().focus_on(_centroid(Teams.Team.BLUE))
	elif _time < 62.0:
		_tank_phase()
	else:
		_once("release", func() -> void:
			_release_inputs()
			ModeManager.release()
			main.selection.select_units(main.get_team_units(Teams.Team.BLUE))
			_set_phase("Kommandoansicht: alle Einheiten greifen das rote HQ an"))
		_reorder_left -= get_physics_process_delta_time()
		if _reorder_left <= 0.0:
			_reorder_left = 3.0
			_order_new_attackers()
		_camera().focus_on(_battle_focus())


func _tank_phase() -> void:
	var tank := _blue_tank()
	if _time < 34.0:
		if tank == null:
			return
		_once("possess_tank", func() -> void:
			ModeManager.possess(tank)
			_set_phase("Panzer übernommen: W/A/S/D fahren, Maus dreht den Turm"))
		_drive_tank()
	elif _time < 38.0:
		_once("exit", func() -> void:
			_release_inputs()
			if ModeManager.possessed_unit is Tank:
				ModeManager.interact()
			_set_phase("E: Besatzung steigt aus"))
	elif _time < 41.0:
		_once("enter", func() -> void:
			ModeManager.interact()
			_set_phase("E: wieder einsteigen"))
	else:
		if ModeManager.possessed_unit is Tank:
			_drive_tank()
		elif _time > 42.0 and tank != null and tank.can_be_possessed():
			ModeManager.possess(tank)


## Fährt den übernommenen Panzer über das Navmesh nach Norden, zielt und schießt auf Feinde in Sicht.
func _drive_tank() -> void:
	var tank := ModeManager.possessed_unit as Tank
	if tank == null or not is_instance_valid(tank):
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var enemy := _visible_enemy(tank)
	var waypoint := _next_path_point(tank, _map().get_start_zone_center(Teams.Team.RED))
	var aim_point := waypoint + Vector3.UP * 1.5
	if enemy != null:
		aim_point = enemy.global_position + Vector3.UP * 1.0
		_set_phase("Panzer: Feind in Sicht, Feuer!")
	elif _phase.begins_with("Panzer: Feind"):
		_set_phase("Panzer rückt vor")
	var aligned := _aim_at(tank, aim_point)
	# Lenken wie ein Spieler: A/D, bis die Wanne grob zum Wegpunkt zeigt, dann W.
	var to := waypoint - tank.global_position
	var hull := -tank.global_basis.z
	var angle := Vector2(hull.x, hull.z).angle_to(Vector2(to.x, to.z))
	_set_action("move_left", angle < -deg_to_rad(12.0))
	_set_action("move_right", angle > deg_to_rad(12.0))
	var close := enemy != null and tank.global_position.distance_to(enemy.global_position) < 30.0
	var forward := not close and absf(angle) < deg_to_rad(50.0)
	var delta := get_physics_process_delta_time()
	var moved := tank.global_position.distance_to(_last_tank_pos)
	_last_tank_pos = tank.global_position
	if forward and moved < 1.0 * delta:
		_stuck_time += delta
	else:
		_stuck_time = 0.0
	if _stuck_time > 1.5:
		_stuck_time = 0.0
		_reverse_left = 1.8
		print("[Demo] %5.1fs Panzer festgefahren bei (%.0f, %.0f): zurücksetzen" % [_time,
			tank.global_position.x, tank.global_position.z])
	if _reverse_left > 0.0:
		_reverse_left -= delta
		_set_action("move_forward", false)
		_set_action("move_back", true)
		_set_action("move_left", false)
		_set_action("move_right", true)
	else:
		_set_action("move_back", false)
		_set_action("move_forward", forward)
	# Kanone ist halbautomatisch: Taste kurz drücken und wieder loslassen.
	if enemy != null and aligned and tank.weapon.state.ammo > 0 and not _fire_pressed:
		Input.action_press("fire")
		_fire_pressed = true
	elif _fire_pressed:
		Input.action_release("fire")
		_fire_pressed = false


## Hält Kaserne (2 in der Schlange) und fertige Fabrik (1) beschäftigt; Sammelpunkt West.
func _keep_producing() -> void:
	var rally: Vector3 = _map().get_supply_points()[0].global_position
	for building: Building in [_blue_barracks(), _blue_factory()]:
		if building == null or not building.is_complete():
			continue
		var production := building.get_production()
		if not _done.has("rally_%s" % building.name):
			_done["rally_%s" % building.name] = true
			production.set_rally_point(rally)
		var wanted := 2 if building == _blue_barracks() else 1
		if production.queue.items.size() < wanted:
			production.order_unit(production.options[0])


## Schickt alle blauen Einheiten, die noch keinen Angriffsbefehl haben, gegen das rote HQ.
func _order_new_attackers() -> void:
	var red_hq := _map().get_headquarters(Teams.Team.RED)
	if red_hq == null or not is_instance_valid(red_hq):
		return
	var fresh: Array = []
	for unit: Unit in main.get_team_units(Teams.Team.BLUE):
		if unit == ModeManager.possessed_unit or _attackers.has(unit.get_instance_id()):
			continue
		_attackers[unit.get_instance_id()] = true
		fresh.append(unit)
	if not fresh.is_empty():
		main.orders.order_attack_building(fresh, red_hq)


func _next_path_point(unit: Unit, target: Vector3) -> Vector3:
	var nav_map := _map().navigation_region.get_navigation_map()
	var path := NavigationServer3D.map_get_path(nav_map, unit.global_position, target, true)
	for point in path:
		if Vector2(point.x - unit.global_position.x, point.z - unit.global_position.z).length() > 4.0:
			return point
	return target


func _set_action(action: String, pressed: bool) -> void:
	if pressed:
		Input.action_press(action)
	else:
		Input.action_release(action)


func _once(key: String, callable: Callable) -> void:
	if _done.has(key):
		return
	_done[key] = true
	callable.call()


func _map() -> TestMap:
	return main.get_node("TestMap")


func _blue_tank() -> Tank:
	for unit in main.get_team_units(Teams.Team.BLUE):
		if unit is Tank:
			return unit
	return null


func _blue_soldiers() -> Array:
	return main.get_team_units(Teams.Team.BLUE).filter(func(u: Unit) -> bool: return not (u is Tank))


func _blue_barracks() -> Building:
	for building in main.get_team_buildings(Teams.Team.BLUE):
		if building.data != null and building.data.display_name == "Kaserne":
			return building
	return null


func _blue_factory() -> Building:
	for building in main.get_team_buildings(Teams.Team.BLUE):
		if building.data == FactoryData:
			return building
	return null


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
	_fire_pressed = false
	for action: String in ["fire", "move_forward", "move_left", "move_right", "move_back"]:
		Input.action_release(action)


func _on_match_ended(winning_team: int) -> void:
	_ended_at = _time
	_set_phase(MatchRules.result_text(winning_team))
	print("[Demo] Partie entschieden nach %.1fs, Sieger: %s" % [_time, Teams.name_of(winning_team)])


func _finish() -> void:
	_log_status()
	print("[Demo] Ende")
	get_tree().quit()
