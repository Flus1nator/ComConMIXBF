extends Node
## Spielt eine Demo-Runde automatisch ab (für Gameplay-Videos und Rauchtests in der CI).
## Nutzt nur dieselben Wege wie ein Spieler: Auswahl, Befehle, Bauleiste, ModeManager und
## Input-Aktionen. Gehört nicht zum Spiel (tools/ wird nicht exportiert).
##
## Ablauf (Phase 3): Basis im Nebel → Fabrik platzieren → Soldaten und Scharfschütze bestellen,
## Schützengraben und Geschützturm vor der Basis →
## Nachschubpunkt einnehmen → Panzer übernehmen, aus- und wieder einsteigen → Flugfeld bauen →
## Artillerie beschießt das rote HQ → Scharfschütze mit Zielfernrohr → Hubschrauber fliegen →
## Kommandoansicht, Angriff aller Einheiten auf das rote HQ → Sieg.

const END_TIME := 240.0
const FactoryData := preload("res://src/data/buildings/factory.tres")
const AirfieldData := preload("res://src/data/buildings/airfield.tres")
const SoldierData := preload("res://src/data/units/soldier.tres")
const SniperData := preload("res://src/data/units/sniper.tres")
const TankData := preload("res://src/data/units/tank.tres")
const ArtilleryData := preload("res://src/data/units/artillery.tres")
const HeliData := preload("res://src/data/units/helicopter.tres")
const JetData := preload("res://src/data/units/jet.tres")
const TrenchData := preload("res://src/data/buildings/trench.tres")
const TurretData := preload("res://src/data/buildings/turret.tres")
## Plätze für Schützengraben und Geschützturm vor der Basis (der erste freie wird genommen).
const DEFENSE_SITES := [Vector3(-14, 0, 66), Vector3(14, 0, 66), Vector3(-24, 0, 70), Vector3(24, 0, 70)]
const FACTORY_SITE := Vector3(34, 0, 84)
## Bevorzugte Flugfeld-Plätze: seitlich der Basis, damit der Ausgang frei bleibt.
const AIRFIELD_SITES := [Vector3(-44, 0, 84), Vector3(58, 0, 84), Vector3(-44, 0, 60)]
## Produktionsfolge je Gebäude (wiederholt sich).
const BARRACKS_CYCLE := [SoldierData, SoldierData, SniperData]
const FACTORY_CYCLE := [ArtilleryData, TankData, TankData]
const AIRFIELD_CYCLE := [HeliData, JetData]
## Ab hier greifen alle Einheiten das rote HQ an.
const ATTACK_TIME := 118.0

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
## Wie viele Aufträge je Gebäude schon bestellt wurden (für die Produktionsfolge).
var _ordered: Dictionary = {}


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
	main.economy.get_team(Teams.Team.BLUE).money += 4000.0
	main.economy.get_team(Teams.Team.BLUE).metal += 1500.0
	main.economy.get_team(Teams.Team.RED).money = 0.0
	print("[Demo] Start, Version %s" % ProjectSettings.get_setting("application/config/version"))


func _physics_process(delta: float) -> void:
	_time += delta
	_log_left -= delta
	if _log_left <= 0.0:
		_log_left = 2.0
		_log_status()
		if int(_time / 10.0) != int((_time - 2.0) / 10.0):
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
					_order_next(barracks, BARRACKS_CYCLE)
			_place_defense(TrenchData)
			_place_defense(TurretData)
			_set_phase("Kaserne bestellt Truppen, vor der Basis entstehen Schützengraben und Geschützturm"))
		_camera().focus_on(Vector3(-15, 0, 86))
	elif _time < 16.0:
		_once("capture", func() -> void:
			var soldiers := _blue_soldiers()
			var points := _map().get_supply_points()
			main.selection.select_units(soldiers)
			main.orders.order_move(soldiers, points[0].global_position)
			_set_phase("Soldaten nehmen gemeinsam den Nachschubpunkt West ein"))
		_camera().focus_on(_centroid(Teams.Team.BLUE))
	elif _time < 50.0:
		_tank_phase()
	elif _time < 64.0:
		_sniper_phase()
	elif _time < 80.0:
		_artillery_phase()
	elif _time < ATTACK_TIME:
		_air_phase()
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
	if _time >= 40.0:
		_place_airfield()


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


## Hält Kaserne (2 in der Schlange), Fabrik und Flugfeld (je 1) beschäftigt; Sammelpunkt West.
func _keep_producing() -> void:
	var rally: Vector3 = _map().get_supply_points()[0].global_position
	var plan := [[_blue_barracks(), BARRACKS_CYCLE, 2], [_blue_factory(), FACTORY_CYCLE, 1],
		[_blue_building(AirfieldData), AIRFIELD_CYCLE, 1]]
	for entry: Array in plan:
		var building := entry[0] as Building
		if building == null or not building.is_complete():
			continue
		var production := building.get_production()
		if not _done.has("rally_%s" % building.name):
			_done["rally_%s" % building.name] = true
			production.set_rally_point(rally)
		if production.queue.items.size() < int(entry[2]):
			_order_next(building, entry[1])


## Bestellt die nächste Einheit aus `cycle` in `building`.
func _order_next(building: Building, cycle: Array) -> void:
	var count := int(_ordered.get(building.name, 0))
	if building.get_production().order_unit(cycle[count % cycle.size()]):
		_ordered[building.name] = count + 1


## Setzt ein Verteidigungsbauwerk auf den ersten freien Platz aus DEFENSE_SITES.
func _place_defense(data: BuildingData) -> void:
	for site: Vector3 in DEFENSE_SITES:
		if main.placement_problem(data, Teams.Team.BLUE, site).is_empty():
			var where := Transform3D(BuildingPlacer.facing_basis(Teams.Team.BLUE), site)
			if main.place_building(data, Teams.Team.BLUE, where) != null:
				print("[Demo] %5.1fs %s bei %s" % [_time, data.display_name, site])
				return


## Setzt das Flugfeld auf den ersten freien Bauplatz vor dem HQ, sobald die Fabrik steht.
func _place_airfield() -> void:
	if _done.has("airfield") or _blue_factory() == null or not _blue_factory().is_complete():
		return
	var hq := _map().get_headquarters(Teams.Team.BLUE)
	if hq == null:
		return
	var forward := _map().get_start_zone_center(Teams.Team.RED) - hq.global_position
	var sites: Array = AIRFIELD_SITES.duplicate()
	sites.append_array(CommanderPlan.candidate_sites(hq.global_position, forward))
	for site: Vector3 in sites:
		if main.placement_problem(AirfieldData, Teams.Team.BLUE, site).is_empty():
			var where := Transform3D(BuildingPlacer.facing_basis(Teams.Team.BLUE), site)
			if main.place_building(AirfieldData, Teams.Team.BLUE, where) != null:
				_done["airfield"] = true
				print("[Demo] %5.1fs Flugfeld bei %s" % [_time, site])
				return


## Artillerie aus der Fabrik beschießt das rote HQ (indirektes Feuer), die Kamera schaut zu.
func _artillery_phase() -> void:
	_once("artillery_release", func() -> void:
		_release_inputs()
		ModeManager.release()
		_set_phase("Kommandoansicht: Fabrik baut Artillerie"))
	var artillery := _blue_unit_of(ArtilleryData)
	var red_hq := _map().get_headquarters(Teams.Team.RED)
	if artillery != null and red_hq != null and not _done.has("artillery"):
		_done["artillery"] = true
		main.selection.select_units([artillery])
		main.orders.order_attack_building([artillery], red_hq)
		_attackers[artillery.get_instance_id()] = true
		_set_phase("Artillerie: Steilfeuer auf das rote HQ")
	_camera().focus_on(artillery.global_position if artillery != null else Vector3(34, 0, 70))


## Scharfschütze übernehmen, Zielfernrohr (Rechtsklick) und auf Feinde in Reichweite schießen.
func _sniper_phase() -> void:
	var sniper := _blue_unit_of(SniperData)
	if sniper == null:
		_camera().focus_on(_centroid(Teams.Team.BLUE))
		return
	if ModeManager.possessed_unit != sniper:
		_once("possess_sniper", func() -> void:
			_release_inputs()
			ModeManager.possess(sniper)
			_set_phase("Scharfschütze übernommen: Rechtsklick öffnet das Zielfernrohr"))
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Input.action_press("aim")
	var enemy := _visible_enemy(sniper, 220.0)
	if not _done.has("sniper_view"):
		_done["sniper_view"] = _open_view_point(sniper)
	var point: Vector3 = _done["sniper_view"]
	if enemy != null:
		point = enemy.global_position + Vector3.UP * 1.4
		point += Vector3.UP * Ballistics.drop_at(sniper.global_position.distance_to(point),
			sniper.weapon.data.projectile_speed, sniper.weapon.projectile_gravity())
	_tap_fire(_aim_at(sniper, point) and enemy != null and sniper.weapon.state.ammo > 0)


## Blickpunkt mit freier Sicht (mind. 80 m) möglichst in Richtung rote Basis, damit das Zielfernrohr
## nicht auf eine Wand zeigt.
func _open_view_point(unit: Unit) -> Vector3:
	var eye := unit.get_eye_position()
	var to_red := _map().get_start_zone_center(Teams.Team.RED) - eye
	var base_yaw := atan2(-to_red.x, -to_red.z)
	for offset_deg: float in [0.0, 15.0, -15.0, 30.0, -30.0, 45.0, -45.0, 60.0, -60.0, 90.0, -90.0]:
		var yaw := base_yaw + deg_to_rad(offset_deg)
		var direction := Vector3(-sin(yaw), 0.02, -cos(yaw)).normalized()
		var query := PhysicsRayQueryParameters3D.create(eye, eye + direction * 100.0)
		query.exclude = [unit.get_rid()]
		if unit.get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			return eye + direction * 100.0
	return eye + Vector3(-sin(base_yaw), 0.0, -cos(base_yaw)) * 100.0


## Hubschrauber übernehmen, steigen und Richtung rote Basis fliegen, Feinde unter Beschuss nehmen.
func _air_phase() -> void:
	var heli := _blue_unit_of(HeliData) as Aircraft
	if heli == null:
		_once("air_wait", func() -> void:
			_release_inputs()
			Input.action_release("aim")
			ModeManager.release()
			_set_phase("Kommandoansicht: Flugfeld baut einen Hubschrauber"))
		var airfield := _blue_building(AirfieldData)
		_camera().focus_on(airfield.global_position if airfield != null else Vector3(5, 0, 70))
		return
	if ModeManager.possessed_unit != heli:
		_once("possess_heli", func() -> void:
			_release_inputs()
			Input.action_release("aim")
			ModeManager.possess(heli)
			_set_phase("Hubschrauber übernommen: Leertaste steigt, W fliegt vorwärts"))
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var altitude := heli.get_altitude()
	_set_action("jump", altitude < 18.0)
	var target := _map().get_start_zone_center(Teams.Team.RED)
	var enemy := _visible_enemy(heli, 90.0)
	var point := Vector3(target.x, heli.global_position.y - 4.0, target.z)
	if enemy != null:
		point = enemy.global_position + Vector3.UP
		_set_phase("Hubschrauber: Feind in Sicht, Feuer!")
	var aligned := _aim_at(heli, point)
	var flat := Vector2(target.x - heli.global_position.x, target.z - heli.global_position.z).length()
	_set_action("move_forward", altitude > 8.0 and flat > 40.0 and enemy == null)
	_set_action("fire", enemy != null and aligned)


## Halbautomatische Waffen: Taste kurz drücken und wieder loslassen.
func _tap_fire(want: bool) -> void:
	if want and not _fire_pressed:
		Input.action_press("fire")
		_fire_pressed = true
	elif _fire_pressed:
		Input.action_release("fire")
		_fire_pressed = false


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
	var nav_map := _map().get_navigation_map_for(unit)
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


func _map() -> GameMap:
	return main.get_node("Map")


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


func _blue_unit_of(data: UnitData) -> Unit:
	for unit: Unit in main.get_team_units(Teams.Team.BLUE):
		if unit.data == data and unit.is_alive():
			return unit
	return null


func _blue_building(data: BuildingData) -> Building:
	for building in main.get_team_buildings(Teams.Team.BLUE):
		if building.data == data:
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


func _visible_enemy(unit: Unit, max_distance: float = 70.0) -> Unit:
	var best: Unit = null
	var best_distance := max_distance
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
	var where := "-"
	if possessed != null and is_instance_valid(possessed):
		where = "(%.0f, %.1f, %.0f)" % [possessed.global_position.x, possessed.global_position.y,
			possessed.global_position.z]
	print("[Demo] %5.1fs Modus=%s Blau=%d Rot=%d Spieler-LP=%s Munition=%s Pos=%s FPS=%d" % [_time,
		ModeManager.mode_name(ModeManager.mode), main.get_team_units(Teams.Team.BLUE).size(),
		main.get_team_units(Teams.Team.RED).size(), hp, ammo, where, Engine.get_frames_per_second()])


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
	for action: String in ["fire", "move_forward", "move_left", "move_right", "move_back", "jump", "aim"]:
		Input.action_release(action)


func _on_match_ended(winning_team: int) -> void:
	_ended_at = _time
	_set_phase(MatchRules.result_text(winning_team))
	print("[Demo] Partie entschieden nach %.1fs, Sieger: %s" % [_time, Teams.name_of(winning_team)])


func _finish() -> void:
	_log_status()
	print("[Demo] Ende, weiter mit dem Kartenrundgang")
	# Ohne Kartenrundgang (z. B. Rauchtest) einfach beenden.
	if OS.get_environment("DEMO_SKIP_TOUR") == "1":
		get_tree().quit()
		return
	get_tree().change_scene_to_file.call_deferred("res://tools/demo/map_tour.tscn")
