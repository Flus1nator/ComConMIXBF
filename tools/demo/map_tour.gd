extends Node
## Kartenrundgang für das Gameplay-Video (AP 4.21): nach der Demo-Partie je Karte ein kurzes Gefecht.
## Beide Teams schicken Soldaten und Panzer zum mittleren Nachschubpunkt, die Kamera fährt mit und dreht sich.
## Gehört nicht zum Spiel (tools/ wird nicht exportiert).

const MAP_IDS: Array[StringName] = [&"river_valley", &"harbor_town", &"mountain_pass"]
const TIME_PER_MAP := 30.0
const SoldierData := preload("res://src/data/units/soldier.tres")
const TankData := preload("res://src/data/units/tank.tres")
const HeliData := preload("res://src/data/units/helicopter.tres")

var _index: int = -1
var _time: float = 0.0
var _battle: Node
var _camera: CommandCamera
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _caption: Label


func _ready() -> void:
	MatchSettings.difficulty = MatchSettings.Difficulty.EASY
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
	_next_map()


func _process(delta: float) -> void:
	if _camera == null or not is_instance_valid(_camera):
		return
	_time += delta
	var t := clampf(_time / TIME_PER_MAP, 0.0, 1.0)
	_camera.focus_on(_from.lerp(_to, smoothstep(0.0, 0.7, t)))
	_camera.rotate_y(deg_to_rad(6.0 * delta))
	if _time >= TIME_PER_MAP:
		_next_map()


func _next_map() -> void:
	if _battle != null:
		_battle.queue_free()
		_battle = null
		_camera = null
	_index += 1
	if _index >= MAP_IDS.size():
		print("[Tour] Ende")
		get_tree().quit()
		return
	var info := MapCatalog.find(MAP_IDS[_index])
	_battle = MatchSetup.create_battle(info)
	add_child(_battle)
	_time = 0.0
	_caption.text = "%s · %s" % [info.display_name, info.description.get_slice(".", 0)]
	print("[Tour] Karte %s" % info.display_name)
	var main := _battle as Node3D
	var map: GameMap = main.call("get_map")
	var center := _middle_point(map)
	for team in [Teams.Team.BLUE, Teams.Team.RED]:
		var spawn := map.get_vehicle_spawn(team)
		var points := map.get_spawn_points(team)
		for i in 6:
			var where: Vector3 = points[i % points.size()] + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2))
			main.call("spawn_unit", SoldierData, team, Transform3D(Basis.IDENTITY, where), center)
		for i in 2:
			main.call("spawn_unit", TankData, team, Transform3D(Basis.IDENTITY, spawn + Vector3(i * 8.0 - 4.0, 0, 0)), center)
		main.call("spawn_unit", HeliData, team, Transform3D(Basis.IDENTITY, spawn + Vector3(0, 0, 0)), center)
	_camera = main.get_node("CommandCamera") as CommandCamera
	_camera.edge_pan_enabled = false
	_from = map.get_start_zone_center(Teams.Team.BLUE).lerp(center, 0.35)
	_to = center
	_camera.set_distance(70.0)
	_camera.focus_on(_from)


func _middle_point(map: GameMap) -> Vector3:
	var best := Vector3.ZERO
	var best_distance := INF
	for point in map.get_supply_points():
		var d := point.global_position.length()
		if d < best_distance:
			best_distance = d
			best = point.global_position
	return best
