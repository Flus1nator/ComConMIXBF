class_name Minimap
extends Control
## Minikarte (AP 4.19) unten rechts: Gelände als Höhenschattierung, Wasser, Nachschubpunkte in Besitzerfarbe,
## eigene Einheiten und Gebäude immer, feindliche nur, wenn der Nebel des Krieges sie zeigt. Der Rahmen zeigt den
## Kamerablick. Linksklick verschiebt die Kamera, Rechtsklick schickt die Auswahl dorthin.
## Ändert keinen Spielzustand selbst: Befehle gehen über CommandOrders.

const SIZE := 200.0
const MARGIN := 16.0
const IMAGE_RESOLUTION := 96
const REFRESH := 0.25

var map: GameMap
var camera: CommandCamera
var orders: CommandOrders
var selection: SelectionManager
var fog: FogOfWar

var _background: ImageTexture
var _left := 0.0


## Weltposition (x/z) → Punkt auf der Minikarte (0..size).
static func world_to_minimap(world: Vector3, bounds: Rect2, size: Vector2) -> Vector2:
	var u := (world.x - bounds.position.x) / bounds.size.x
	var v := (world.z - bounds.position.y) / bounds.size.y
	return Vector2(clampf(u, 0.0, 1.0) * size.x, clampf(v, 0.0, 1.0) * size.y)


## Punkt auf der Minikarte → Weltposition (Höhe 0).
static func minimap_to_world(point: Vector2, bounds: Rect2, size: Vector2) -> Vector3:
	var u := clampf(point.x / size.x, 0.0, 1.0)
	var v := clampf(point.y / size.y, 0.0, 1.0)
	return Vector3(bounds.position.x + u * bounds.size.x, 0.0, bounds.position.y + v * bounds.size.y)


## Größe der Minikarte im Seitenverhältnis der Karte (längste Seite = SIZE).
static func display_size(bounds: Rect2) -> Vector2:
	var longest := maxf(bounds.size.x, bounds.size.y)
	return Vector2(bounds.size.x, bounds.size.y) / longest * SIZE


## Verbindet die Minikarte mit der Partie und zeichnet den Hintergrund.
func setup(game_map: GameMap, command_camera: CommandCamera, command_orders: CommandOrders,
		selection_manager: SelectionManager, fog_of_war: FogOfWar) -> void:
	map = game_map
	camera = command_camera
	orders = command_orders
	selection = selection_manager
	fog = fog_of_war
	custom_minimum_size = display_size(map.get_bounds())
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, MARGIN)
	_background = ImageTexture.create_from_image(render_background(map, IMAGE_RESOLUTION))
	if has_node("/root/ModeManager") and not ModeManager.mode_changed.is_connected(_on_mode_changed):
		ModeManager.mode_changed.connect(_on_mode_changed)
	queue_redraw()


func _on_mode_changed(new_mode: int, _old_mode: int) -> void:
	visible = new_mode == ModeManager.Mode.COMMAND


## Höhenschattiertes Bild der Karte mit Wasser (für den Hintergrund).
static func render_background(game_map: GameMap, resolution: int) -> Image:
	var bounds := game_map.get_bounds()
	var image := Image.create(resolution, resolution, false, Image.FORMAT_RGB8)
	var waters: Array[WaterBody] = []
	if game_map.is_inside_tree():
		for node in game_map.get_tree().get_nodes_in_group(WaterBody.WATER_GROUP):
			if node is WaterBody and game_map.is_ancestor_of(node):
				waters.append(node)
	var step := Vector2(bounds.size.x, bounds.size.y) / resolution
	for py in resolution:
		for px in resolution:
			var x := bounds.position.x + (px + 0.5) * step.x
			var z := bounds.position.y + (py + 0.5) * step.y
			var h := game_map.ground_height(x, z)
			var east := game_map.ground_height(x + step.x, z)
			var south := game_map.ground_height(x, z + step.y)
			var shade := clampf(0.75 + (h - east) * 0.12 + (h - south) * 0.12, 0.45, 1.1)
			var color := Color(0.28, 0.36, 0.2).lerp(Color(0.55, 0.52, 0.45), clampf(h / 25.0, 0.0, 1.0)) * shade
			for water in waters:
				if water.contains_point(Vector3(x, 0, z)):
					color = Color(0.12, 0.25, 0.32)
					break
			image.set_pixel(px, py, color)
	return image


func _process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0:
		_left = REFRESH
		queue_redraw()


func _draw() -> void:
	if map == null:
		return
	var bounds := map.get_bounds()
	var area := size if size.x > 1.0 else display_size(bounds)
	draw_rect(Rect2(Vector2.ZERO, area), Color(0, 0, 0, 0.6))
	if _background != null:
		draw_texture_rect(_background, Rect2(Vector2.ZERO, area), false)
	for point in map.get_supply_points():
		var color := Color(0.85, 0.85, 0.85) if point.owner_team < 0 else Teams.color_of(point.owner_team as Teams.Team)
		draw_circle(world_to_minimap(point.global_position, bounds, area), 4.0, color.lightened(0.2))
	for node in get_tree().get_nodes_in_group("buildings"):
		var building := node as Building
		if building != null and building.is_alive() and _shown(building):
			var at := world_to_minimap(building.global_position, bounds, area)
			draw_rect(Rect2(at - Vector2(3, 3), Vector2(6, 6)), Teams.color_of(building.team))
	for node in get_tree().get_nodes_in_group("units"):
		var unit := node as Unit
		if unit != null and unit.is_alive() and _shown(unit):
			draw_circle(world_to_minimap(unit.global_position, bounds, area), 2.0, Teams.color_of(unit.team).lightened(0.25))
	if camera != null:
		var focus := world_to_minimap(camera.global_position, bounds, area)
		var view := Vector2(camera.get_distance(), camera.get_distance() * 0.6) / Vector2(bounds.size.x, bounds.size.y) * area
		draw_rect(Rect2(focus - view * 0.5, view), Color(1, 1, 1, 0.8), false, 1.5)
	draw_rect(Rect2(Vector2.ZERO, area), Color(0.8, 0.8, 0.8, 0.8), false, 1.0)


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or not button.pressed or map == null:
		return
	var world := minimap_to_world(button.position, map.get_bounds(), size)
	world.y = map.ground_height(world.x, world.z)
	if button.button_index == MOUSE_BUTTON_LEFT and camera != null:
		camera.focus_on(world)
		accept_event()
	elif button.button_index == MOUSE_BUTTON_RIGHT and orders != null and selection != null:
		orders.order_move(selection.get_selected(), world)
		accept_event()


func _shown(node: Node3D) -> bool:
	return fog == null or fog.is_shown(node)
