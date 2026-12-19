extends Node
## Standbilder aller Karten für die Sichtprüfung (nicht Teil des Spiels).
## Aufruf: xvfb-run godot --path . --resolution 1280x720 res://tools/shots/shots.tscn -- <zielordner> [karte|alle] [ansichten…]

const MAP_IDS: Array[StringName] = [&"test_map", &"river_valley", &"harbor_town", &"mountain_pass"]

var _out := "user://shots"


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)
	MatchSettings.difficulty = MatchSettings.Difficulty.EASY
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for id in MAP_IDS:
		if args.size() > 1 and args[1] != "alle" and not String(id).contains(args[1]):
			continue
		var battle := MatchSetup.create_battle(MapCatalog.find(id))
		add_child(battle)
		var camera := battle.get_node("CommandCamera") as CommandCamera
		var map := battle.get_node("Map") as GameMap
		var blue := map.get_start_zone_center(Teams.Team.BLUE)
		var views := [
			["basis", blue + Vector3(0, 0, -20), 55.0, 0.0],
			["mitte", Vector3(0, 0, 0), 90.0, 30.0],
			["nah", blue + Vector3(10, 0, -45), 28.0, 200.0],
			["einheiten", blue + Vector3(0, 0, 2), 14.0, 160.0],
			["hq", blue + Vector3(0, 0, 13), 22.0, 200.0],
			["boden", Vector3.ZERO, 0.0, 0.0],
		]
		if args.size() > 2:
			views = views.filter(func(v): return args.slice(2).has(v[0]))
		for view in views:
			if view[0] == "boden":
				await _ground_shot(battle, blue, id)
				continue
			camera.focus_on(view[1])
			camera.set_distance(view[2])
			camera.rotation.y = deg_to_rad(view[3])
			for _i in 25:
				await get_tree().process_frame
			var image := get_viewport().get_texture().get_image()
			image.save_jpg("%s/%s_%s.jpg" % [_out, id, view[0]], 0.85)
		battle.queue_free()
		await get_tree().process_frame
	get_tree().quit()


## Bild aus Augenhöhe (wie in der Ego-Ansicht) von der eigenen Basis zur Kartenmitte: zeigt Dunst und Horizont.
func _ground_shot(battle: Node, from: Vector3, id: StringName) -> void:
	var eye := Camera3D.new()
	eye.fov = 75.0
	eye.far = 2000.0
	battle.add_child(eye)
	var start := from + Vector3(6, 0, -30)
	var space := eye.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(start + Vector3.UP * 200.0, start + Vector3.DOWN * 50.0, 1))
	var ground_y: float = (hit["position"] as Vector3).y if not hit.is_empty() else 0.0
	eye.global_position = Vector3(start.x, ground_y + 1.7, start.z)
	eye.look_at(Vector3(0, ground_y + 1.0, 0) + Vector3(0, 0, 0))
	eye.make_current()
	for _i in 25:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg("%s/%s_boden.jpg" % [_out, id], 0.85)
	eye.queue_free()
	await get_tree().process_frame
