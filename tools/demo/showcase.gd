extends Node
## Kurzes Vorstellungsvideo für v0.6.0 (nicht Teil des Spiels): neue Gebäude, Typauswahl und Gruppen,
## Panzer über die Brücke, schnelle Einnahme mit vielen Einheiten, danach Hafenstadt und Gebirgspass.
## Aufnahme: godot --path . --resolution 1280x720 --fixed-fps 30 --write-movie out.avi res://tools/demo/showcase.tscn

const SoldierData := preload("res://src/data/units/soldier.tres")
const TankData := preload("res://src/data/units/tank.tres")
const HeliData := preload("res://src/data/units/helicopter.tres")
const RIVER_TIME := 52.0
const TOUR_TIME := 16.0

var _battle: Node3D
var _camera: CommandCamera
var _caption: Label
var _time: float = 0.0
var _stage: int = 0
var _tanks: Array = []
var _soldiers: Array = []
var _tour_from := Vector3.ZERO
var _tour_to := Vector3.ZERO


func _ready() -> void:
	MatchSettings.difficulty = MatchSettings.Difficulty.EASY
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	_caption = Label.new()
	_caption.add_theme_font_size_override("font_size", 30)
	_caption.add_theme_color_override("font_outline_color", Color.BLACK)
	_caption.add_theme_constant_override("outline_size", 8)
	_caption.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 70)
	_caption.grow_horizontal = Control.GROW_DIRECTION_BOTH
	layer.add_child(_caption)
	_start_map(&"river_valley")
	_caption.text = "ComConMIXBF v0.6 · Neue Basisgebäude"


func _process(delta: float) -> void:
	_time += delta
	if _camera == null or not is_instance_valid(_camera):
		return
	match _stage:
		0:
			_river(delta)
		1, 2:
			var t := clampf(_time / TOUR_TIME, 0.0, 1.0)
			_camera.focus_on(_tour_from.lerp(_tour_to, smoothstep(0.0, 0.8, t)))
			_camera.rotate_y(deg_to_rad(5.0 * delta))
			if _time >= TOUR_TIME:
				if _stage == 1:
					_start_tour(&"mountain_pass")
				else:
					print("[Showcase] Ende")
					get_tree().quit()


func _river(delta: float) -> void:
	var map: GameMap = _battle.call("get_map")
	var base := map.get_start_zone_center(Teams.Team.BLUE)
	if _time < 9.0:
		_camera.focus_on(base + Vector3(0, 0, 8))
		_camera.set_distance(lerpf(30.0, 40.0, _time / 9.0))
		_camera.rotate_y(deg_to_rad(10.0 * delta))
		return
	if _soldiers.is_empty():
		_spawn_river_units(map, base)
	if _time < 30.0:
		var alive := _tanks.filter(func(u): return is_instance_valid(u))
		if not alive.is_empty():
			var positions: Array = alive.map(func(u): return (u as Node3D).global_position)
			_camera.focus_on(FormationMath.centroid(positions))
		_camera.set_distance(45.0)
		if _time > 14.0:
			_caption.text = "Panzer fahren über die Brücken"
		return
	var point := _point_named(map, "Brücke Mitte")
	_camera.focus_on(point)
	_camera.set_distance(32.0)
	_camera.rotate_y(deg_to_rad(8.0 * delta))
	_caption.text = "Einnahme: je mehr Einheiten im Kreis, desto schneller (×N)"
	if _time >= RIVER_TIME:
		_start_tour(&"harbor_town")


func _spawn_river_units(map: GameMap, base: Vector3) -> void:
	var main := _battle
	var points := map.get_spawn_points(Teams.Team.BLUE)
	var bridge := _point_named(map, "Brücke Mitte")
	for i in 6:
		var where: Vector3 = points[i % points.size()] + Vector3(randf_range(-1.5, 1.5), 0.2, -3.0)
		_soldiers.append(main.call("spawn_unit", SoldierData, Teams.Team.BLUE, Transform3D(Basis.IDENTITY, where), where))
	var spawn := map.get_vehicle_spawn(Teams.Team.BLUE)
	for i in 3:
		var tank: Unit = main.call("spawn_unit", TankData, Teams.Team.BLUE,
			Transform3D(Basis.IDENTITY, spawn + Vector3(i * 7.0 - 7.0, 0.3, -6.0)), spawn)
		_tanks.append(tank)
	# Wie ein Spieler: Doppelklick-Typauswahl auf einen Soldaten, als Gruppe 1 speichern, zur Brücke schicken.
	var selection: SelectionManager = main.get("selection")
	selection.select_same_type(_soldiers[0], get_viewport().get_camera_3d())
	selection.assign_group(0)
	_caption.text = "Doppelklick: alle Soldaten · Strg+1: Gruppe 1"
	var orders: CommandOrders = main.get("orders")
	orders.order_move(selection.get_selected(), bridge)
	orders.order_move(_tanks, Vector3(0, 0, -40))
	main.call("spawn_unit", HeliData, Teams.Team.BLUE, Transform3D(Basis.IDENTITY, spawn + Vector3(0, 0, 8)), base + Vector3(0, 0, -60))


func _start_map(id: StringName) -> void:
	if _battle != null:
		_battle.queue_free()
	_battle = MatchSetup.create_battle(MapCatalog.find(id)) as Node3D
	add_child(_battle)
	_camera = _battle.get_node("CommandCamera") as CommandCamera
	_camera.edge_pan_enabled = false
	_time = 0.0


func _start_tour(id: StringName) -> void:
	_stage += 1
	_start_map(id)
	var info := MapCatalog.find(id)
	_caption.text = "%s · %s" % [info.display_name, info.description.get_slice(".", 0)]
	var map: GameMap = _battle.call("get_map")
	var center := Vector3.ZERO
	var best := INF
	for point in map.get_supply_points():
		if point.global_position.length() < best:
			best = point.global_position.length()
			center = point.global_position
	for team in [Teams.Team.BLUE, Teams.Team.RED]:
		var spawn := map.get_vehicle_spawn(team)
		var points := map.get_spawn_points(team)
		for i in 5:
			var where: Vector3 = points[i % points.size()] + Vector3(randf_range(-2, 2), 0.2, randf_range(-2, 2))
			_battle.call("spawn_unit", SoldierData, team, Transform3D(Basis.IDENTITY, where), center)
		for i in 2:
			_battle.call("spawn_unit", TankData, team, Transform3D(Basis.IDENTITY, spawn + Vector3(i * 8.0 - 4.0, 0.3, 0)), center)
	_tour_from = map.get_start_zone_center(Teams.Team.BLUE).lerp(center, 0.3)
	_tour_to = center
	_camera.set_distance(75.0)
	_camera.focus_on(_tour_from)


func _point_named(map: GameMap, display_name: String) -> Vector3:
	for point in map.get_supply_points():
		if point.display_name == display_name:
			return point.global_position
	return Vector3.ZERO
