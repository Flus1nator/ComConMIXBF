extends Node
## Fahrtest für alle Karten (headless): Panzer, Artillerie und Soldaten fahren von beiden Basen zu jedem
## Nachschubpunkt und zur gegnerischen Basis. Gemeldet wird, wer nicht ankommt, hängen bleibt oder abstürzt.
##
## Aufruf: godot --headless --fixed-fps 60 --path . res://tools/nav_audit/nav_audit.tscn [-- karte]
## Exit-Code 0 = alle Fahrten angekommen.

const UNIT_SCENES := {
	"Panzer": "res://src/units/tank/tank.tscn",
	"Artillerie": "res://src/units/artillery/artillery.tscn",
	"Soldat": "res://src/units/soldier/soldier.tscn",
}
## Ankunft gilt innerhalb dieses Abstands (m, waagerecht).
const ARRIVE_RADIUS := 9.0
## Sekunden, in denen sich die Einheit keine 1,5 m bewegt = festgefahren.
const STUCK_SECONDS := 12.0

var _failures: int = 0


func _ready() -> void:
	# Notbremse: Bricht ein Skriptfehler den Lauf ab, soll die CI nicht bis zum Zeitlimit hängen.
	get_tree().create_timer(900.0, true, false, true).timeout.connect(func() -> void:
		push_error("NAV AUDIT: Zeitlimit überschritten")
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
	print("NAV AUDIT: %s (%d Fehler)" % ["OK" if _failures == 0 else "FEHLER", _failures])
	get_tree().quit(0 if _failures == 0 else 1)


func _audit_map(info: MapInfo) -> void:
	var world := Node3D.new()
	add_child(world)
	var map := (load(info.scene_path) as PackedScene).instantiate() as GameMap
	map.info = info
	world.add_child(map)
	for _i in 3:
		await get_tree().physics_frame
	var starts := {
		"Blau": [map.get_vehicle_spawn(Teams.Team.BLUE), map.get_spawn_points(Teams.Team.BLUE)[0]],
		"Rot": [map.get_vehicle_spawn(Teams.Team.RED), map.get_spawn_points(Teams.Team.RED)[0]],
	}
	var goals := {}
	for point in map.get_supply_points():
		goals[point.display_name] = point.global_position
	goals["Basis Rot"] = map.get_start_zone_center(Teams.Team.RED)
	goals["Basis Blau"] = map.get_start_zone_center(Teams.Team.BLUE)
	var runs: Array[Dictionary] = []
	var spawned: Array[Unit] = []
	var index := 0
	for kind: String in UNIT_SCENES:
		for side: String in starts:
			for goal_name: String in goals:
				var goal: Vector3 = goals[goal_name]
				var start: Vector3 = starts[side][0 if kind != "Soldat" else 1]
				if Vector2(goal.x - start.x, goal.z - start.z).length() < 30.0:
					continue
				var unit := (load(UNIT_SCENES[kind]) as PackedScene).instantiate() as Unit
				unit.team = Teams.Team.BLUE
				var offset := Vector3((index % 5) * 0.05, 0.3, 0)
				unit.transform = Transform3D(Basis.IDENTITY, start + offset)
				world.add_child(unit)
				unit.set_navigation_map(map.get_navigation_map_for(unit))
				for other in spawned:
					unit.add_collision_exception_with(other)
				spawned.append(unit)
				runs.append({"unit": unit, "name": "%s %s → %s" % [kind, side, goal_name], "goal": goal,
					"since": 0.0, "done": false, "result": ""})
				index += 1
	await get_tree().physics_frame
	for run in runs:
		var unit := run["unit"] as Unit
		(unit.ai_controller as AIController).move_to(run["goal"])
	var elapsed := 0.0
	var limit := 240.0
	while elapsed < limit:
		await get_tree().physics_frame
		var delta := 1.0 / Engine.physics_ticks_per_second
		elapsed += delta
		var open := 0
		for run in runs:
			if run["done"]:
				continue
			if not is_instance_valid(run["unit"]):
				run["done"] = true
				run["result"] = "ZERSTÖRT/ENTFERNT nach %.0f s bei %s" % [elapsed, _fmt(run.get("last", Vector3.ZERO))]
				continue
			var unit := run["unit"] as Unit
			run["last"] = unit.global_position
			var goal: Vector3 = run["goal"]
			var distance := Vector2(unit.global_position.x - goal.x, unit.global_position.z - goal.z).length()
			var ground := map.ground_height(unit.global_position.x, unit.global_position.z)
			if unit.global_position.y < ground - 3.0:
				run["done"] = true
				run["result"] = "ABGESTÜRZT bei %s" % _fmt(unit.global_position)
				continue
			if distance <= ARRIVE_RADIUS:
				run["done"] = true
				run["result"] = "ok (%.0f s)" % elapsed
				continue
			var anchor: Variant = run.get("anchor")
			if anchor == null or (unit.global_position - (anchor as Vector3)).length() > 1.5:
				run["anchor"] = unit.global_position
				run["since"] = elapsed
			elif elapsed - float(run["since"]) > STUCK_SECONDS:
				run["done"] = true
				run["result"] = "FESTGEFAHREN bei %s (noch %.0f m)%s" % [_fmt(unit.global_position), distance, _path_hint(unit)]
				continue
			open += 1
		if open == 0:
			break
	print("== %s ==" % info.display_name)
	for run in runs:
		var result: String = run["result"]
		if result.is_empty():
			result = "ZEITÜBERSCHREITUNG bei %s" % _fmt(run.get("last", Vector3.ZERO))
		if not result.begins_with("ok"):
			_failures += 1
		print("  %s: %s" % [run["name"], result])
	world.queue_free()
	await get_tree().process_frame


## Nächste Wegpunkte der Einheit (nur mit -- verbose).
static func _path_hint(unit: Unit) -> String:
	if not OS.get_cmdline_user_args().has("verbose"):
		return ""
	var agent := unit.get_node_or_null("NavigationAgent3D") as NavigationAgent3D
	if agent == null:
		return ""
	var path := agent.get_current_navigation_path()
	var index := agent.get_current_navigation_path_index()
	var points: Array[String] = []
	for i in range(maxi(index - 1, 0), mini(index + 3, path.size())):
		points.append(_fmt(path[i]))
	var contacts: Array[String] = []
	for i in unit.get_slide_collision_count():
		var hit := unit.get_slide_collision(i)
		contacts.append("%s n=%s" % [(hit.get_collider() as Node).name if hit.get_collider() is Node else "?",
			_fmt(hit.get_normal())])
	return " Weg: %s | nächster=%s fertig=%s dir=%s Boden=%s Kontakte: %s" % [", ".join(points),
		_fmt(agent.get_next_path_position()), agent.is_navigation_finished(), _fmt(unit.move_direction),
		unit.is_on_floor(), ", ".join(contacts)]


static func _fmt(p: Vector3) -> String:
	return "(%.1f, %.1f, %.1f)" % [p.x, p.y, p.z]
