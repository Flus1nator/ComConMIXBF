extends Node
## Marschtest für Gruppen (headless): Auf jeder Karte bekommt ein gemischter Trupp (Soldaten und Panzer) über
## `CommandOrders.order_move` nacheinander Marschbefehle zu den Nachschubpunkten. Gemessen wird, ob alle ankommen,
## wie lange es dauert, wie oft jemand festsitzt und wie weit sich der Trupp unterwegs auseinanderzieht.
## Bei Fehlern stehen die offenen Einheiten mit Pfad, Stößen und Nachbarn darunter (zur Fehlersuche).
##
## Aufruf: godot --headless --fixed-fps 60 --path . res://tools/group_audit/group_audit.tscn [-- karte]
## Exit-Code 0 = alle Einheiten sind bei jedem Befehl angekommen.

const SOLDIER_SCENE := "res://src/units/soldier/soldier.tscn"
const TANK_SCENE := "res://src/units/tank/tank.tscn"
const SOLDIERS := 10
const TANKS := 3
## Zeitlimit je Marschbefehl (s).
const LEG_LIMIT := 150.0

var _failures: int = 0


func _ready() -> void:
	get_tree().create_timer(4000.0, true, false, true).timeout.connect(func() -> void:
		push_error("GROUP AUDIT: Zeitlimit überschritten")
		get_tree().quit(2))
	_run.call_deferred()


func _run() -> void:
	var only := ""
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		only = args[0]
	for info: MapInfo in MapCatalog.all():
		if not only.is_empty() and not info.scene_path.contains(only):
			continue
		await _audit_map(info)
	print("GROUP AUDIT: %s (%d Fehler)" % ["OK" if _failures == 0 else "FEHLER", _failures])
	get_tree().quit(0 if _failures == 0 else 1)


func _audit_map(info: MapInfo) -> void:
	var world := Node3D.new()
	add_child(world)
	var map := (load(info.scene_path) as PackedScene).instantiate() as GameMap
	map.info = info
	world.add_child(map)
	var orders := CommandOrders.new()
	world.add_child(orders)
	for _i in 3:
		await get_tree().physics_frame
	var units: Array = []
	var soldier_start := map.get_spawn_points(Teams.Team.BLUE)[0]
	var tank_start := map.get_vehicle_spawn(Teams.Team.BLUE)
	for i in SOLDIERS + TANKS:
		var is_tank := i >= SOLDIERS
		var unit := (load(TANK_SCENE if is_tank else SOLDIER_SCENE) as PackedScene).instantiate() as Unit
		unit.team = Teams.Team.BLUE
		var start := tank_start if is_tank else soldier_start
		var k := i - SOLDIERS if is_tank else i
		var spacing := 6.0 if is_tank else 1.6
		unit.transform = Transform3D(Basis.IDENTITY, start + Vector3((k % 4) * spacing, 0.5, int(k / 4.0) * spacing))
		world.add_child(unit)
		unit.set_navigation_map(map.get_navigation_map_for(unit))
		units.append(unit)
		(unit.ai_controller as AIController).stuck_detected.connect(func() -> void:
			unit.set_meta("stuck", int(unit.get_meta("stuck", 0)) + 1))
	for _i in 3:
		await get_tree().physics_frame
	print("== %s ==" % info.display_name)
	var goals: Array[Vector3] = []
	var names: Array[String] = []
	for point in map.get_supply_points():
		goals.append(point.global_position)
		names.append(point.display_name)
	goals.append(map.get_start_zone_center(Teams.Team.BLUE))
	names.append("zurück zur Basis")
	for leg in goals.size():
		for u: Unit in units:
			u.set_meta("stuck", 0)
		var targets := orders.order_move(units, goals[leg])
		var elapsed := 0.0
		var max_spread := 0.0
		var arrived := false
		while elapsed < LEG_LIMIT:
			await get_tree().physics_frame
			elapsed += 1.0 / Engine.physics_ticks_per_second
			max_spread = maxf(max_spread, _soldier_spread(units))
			if units.all(func(u: Unit) -> bool: return (u.ai_controller as AIController).is_idle()):
				arrived = true
				break
		var worst := 0.0
		var too_far := false
		for i in units.size():
			var u := units[i] as Unit
			var off := Vector2(u.global_position.x - targets[i].x, u.global_position.z - targets[i].z).length()
			worst = maxf(worst, off)
			# Erlaubt: im Gedränge am Ziel oder hinter angekommenen Kameraden angestellt. Nicht erlaubt: ins Wasser
			# oder in eine Senke gerutscht.
			too_far = too_far or off > AIController.GROUP_SETTLE_DISTANCE \
				or u.global_position.y < map.ground_height(u.global_position.x, u.global_position.z) - 1.0
		var stuck := 0
		for u: Unit in units:
			stuck += int(u.get_meta("stuck", 0))
		var ok := arrived and not too_far
		if not ok:
			_failures += 1
			for i in units.size():
				var u := units[i] as Unit
				var ai := u.ai_controller as AIController
				if not ai.is_idle():
					print("      offen: %s bei %s, noch %.1f m zum Platz %s, Zustand %d" % [u.data.display_name,
						_fmt(u.global_position), Vector2(u.global_position.x - targets[i].x,
						u.global_position.z - targets[i].z).length(), _fmt(targets[i]), ai.state])
					print("        Boden=%s Tempo=%s Gelände=%.2f Pos=%s Stöße: %s" % [u.is_on_floor(), _fmt(u.velocity),
						u.terrain_speed_factor, u.global_position, _collisions(u)])
					var agent := u.get_node("NavigationAgent3D") as NavigationAgent3D
					print("        Pfad: fertig=%s erreichbar=%s nächster=%s Ziel=%s Punkte=%d Bewegung=%s" % [
						agent.is_navigation_finished(), agent.is_target_reachable(), _fmt(agent.get_next_path_position()),
						_fmt(agent.target_position), agent.get_current_navigation_path().size(), u.move_direction])
					var query := PhysicsShapeQueryParameters3D.new()
					var sphere := SphereShape3D.new()
					sphere.radius = 1.5
					query.shape = sphere
					query.transform = Transform3D(Basis.IDENTITY, u.global_position + Vector3.UP)
					query.exclude = [u.get_rid()]
					var hit_names: Array[String] = []
					for hit in u.get_world_3d().direct_space_state.intersect_shape(query, 8):
						var c := hit["collider"] as Node
						hit_names.append("%s(%s)" % [c.name, c.get_parent().name if c.get_parent() else ""])
					print("        nahe: %s" % ", ".join(hit_names))
					for other: Unit in units:
						var d := other.global_position.distance_to(u.global_position)
						if other != u and d < 9.0:
							print("        Nachbar %s in %.1f m (%s), untätig=%s" % [other.data.display_name, d,
								_fmt(other.global_position), (other.ai_controller as AIController).is_idle()])
		print("  → %s: %s nach %.0f s · größte Abweichung vom Platz %.1f m · Festsitzen %d× · Soldaten-Ausdehnung max. %.0f m"
			% [names[leg], "ok" if ok else "NICHT ANGEKOMMEN", elapsed, worst, stuck, max_spread])
	world.queue_free()
	await get_tree().process_frame


## Größter Abstand zweier Soldaten (m), Maß für den Zusammenhalt der Gruppe.
static func _soldier_spread(units: Array) -> float:
	var result := 0.0
	for i in units.size():
		var a := units[i] as Unit
		if a.data.is_vehicle:
			continue
		for j in range(i + 1, units.size()):
			var b := units[j] as Unit
			if b.data.is_vehicle:
				continue
			result = maxf(result, a.global_position.distance_to(b.global_position))
	return result


static func _fmt(p: Vector3) -> String:
	return "(%.0f, %.0f, %.0f)" % [p.x, p.y, p.z]


static func _collisions(u: Unit) -> String:
	var parts: Array[String] = []
	for i in u.get_slide_collision_count():
		var c := u.get_slide_collision(i)
		var node := c.get_collider() as Node
		parts.append("%s n=%s" % [node.name if node else "?", _fmt(c.get_normal() * 10.0)])
	return ", ".join(parts)
