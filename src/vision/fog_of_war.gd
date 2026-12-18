class_name FogOfWar
extends Node3D
## Nebel des Krieges für das Spielerteam.
##
## Rechnet regelmäßig das Sichtraster aus eigenen Einheiten (sight_range) und Gebäuden neu,
## verdeckt die Karte mit einer dunklen Fläche und blendet feindliche Einheiten außerhalb der Sicht aus.
## Feindliche Gebäude bleiben sichtbar, sobald sie einmal erkundet sind.
## Im Direktmodus sieht der Spieler mit den Augen der Einheit: dann sind Nebel und Ausblenden aus.

## Sekunden zwischen zwei Neuberechnungen.
@export var refresh_interval: float = 0.2
## Sichtweite von Gebäuden zusätzlich zu ihrer halben Größe (m).
@export var building_sight: float = 25.0
## Nebel ein/aus (z. B. zum Testen).
@export var enabled: bool = true

const UNEXPLORED_ALPHA := 0.88
const EXPLORED_ALPHA := 0.5
## Plateau des Hügels (Mitte, halbe Kantenlänge, Höhe), damit der Nebel auch oben liegt.
const PLATEAU_HALF := 15.0
const PLATEAU_HEIGHT := 4.0

var grid := VisionGrid.new()
var team: Teams.Team = Teams.PLAYER_TEAM

var _left := 0.0
var _image: Image
var _texture: ImageTexture
var _material: StandardMaterial3D
var _planes: Array[MeshInstance3D] = []


func _ready() -> void:
	_image = Image.create(grid.cells_per_side, grid.cells_per_side, false, Image.FORMAT_RGBA8)
	_texture = ImageTexture.create_from_image(_image)
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.albedo_texture = _texture
	_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var extent := grid.half_extent
	_add_plane(Vector2(2.0 * extent, 2.0 * extent), Vector3(0, 0.25, 0), Vector2.ONE, Vector2.ZERO)
	# Eigene Fläche auf dem Plateau, die denselben Ausschnitt der Textur zeigt.
	var uv_scale := Vector2.ONE * (2.0 * PLATEAU_HALF) / (2.0 * extent)
	var uv_offset := Vector2.ONE * (extent - PLATEAU_HALF) / (2.0 * extent)
	_add_plane(Vector2(2.0 * PLATEAU_HALF, 2.0 * PLATEAU_HALF), Vector3(0, PLATEAU_HEIGHT + 0.25, 0), uv_scale,
		uv_offset)
	if has_node("/root/ModeManager"):
		ModeManager.mode_changed.connect(func(_new: int, _old: int) -> void: refresh())
	refresh()


func _process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0:
		_left = refresh_interval
		refresh()


## Rechnet Sicht und Darstellung sofort neu.
func refresh() -> void:
	if not is_inside_tree():
		return
	grid.clear_visible()
	for node in get_tree().get_nodes_in_group("team_%d" % team):
		var unit := node as Unit
		if unit != null and unit.is_alive():
			grid.reveal_circle(unit.global_position, unit.data.sight_range)
			continue
		var building := node as Building
		if building != null and building.is_alive():
			var size := building.data.size if building.data != null else Vector3(8, 4, 8)
			grid.reveal_circle(building.global_position, building_sight + maxf(size.x, size.z) * 0.5)
	var active := is_fog_active()
	for plane in _planes:
		plane.visible = active
	_apply_visibility(active)
	if active:
		_update_texture()


## Wirkt der Nebel gerade? (Nur in der Kommandoansicht.)
func is_fog_active() -> bool:
	if not enabled:
		return false
	return not has_node("/root/ModeManager") or ModeManager.is_command_mode()


## Sieht der Spieler `node` gerade? (Eigene immer; feindliche Einheiten nur in Sicht, Gebäude ab Erkundung.)
func is_shown(node: Node3D) -> bool:
	if not is_fog_active():
		return true
	var node_team: Variant = node.get("team")
	if node_team == null or int(node_team) == team:
		return true
	if node is Building:
		return grid.is_explored(node.global_position)
	return grid.is_visible(node.global_position)


func _apply_visibility(_active: bool) -> void:
	for node in get_tree().get_nodes_in_group("units"):
		var unit := node as Unit
		if unit != null:
			unit.visible = is_shown(unit)
	for node in get_tree().get_nodes_in_group("buildings"):
		var building := node as Building
		if building != null:
			building.visible = is_shown(building)


func _update_texture() -> void:
	var n := grid.cells_per_side
	for y in n:
		for x in n:
			var state := grid.state_at(Vector2i(x, y))
			var alpha := 0.0 if state == 2 else (EXPLORED_ALPHA if state == 1 else UNEXPLORED_ALPHA)
			_image.set_pixel(x, y, Color(0.02, 0.03, 0.05, alpha))
	_texture.update(_image)


func _add_plane(size: Vector2, at: Vector3, uv_scale: Vector2, uv_offset: Vector2) -> void:
	var mesh := PlaneMesh.new()
	mesh.size = size
	var material := _material.duplicate() as StandardMaterial3D
	material.uv1_scale = Vector3(uv_scale.x, uv_scale.y, 1.0)
	material.uv1_offset = Vector3(uv_offset.x, uv_offset.y, 0.0)
	mesh.material = material
	var plane := MeshInstance3D.new()
	plane.mesh = mesh
	plane.position = at
	plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(plane)
	_planes.append(plane)
