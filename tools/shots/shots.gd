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
		]
		if args.size() > 2:
			views = views.filter(func(v): return args.slice(2).has(v[0]))
		for view in views:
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
