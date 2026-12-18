class_name WaterBody
extends Area3D
## Wasserfläche (AP 4.6): Teich, Fluss oder Furt.
##
## Soldaten waten langsamer hindurch (`wade_factor`). Bodenfahrzeuge werden von einer unsichtbaren
## Sperre auf der Physikebene `VEHICLE_BLOCKER_LAYER` aufgehalten, die nur Fahrzeuge treffen, und
## umfahren das Wasser, weil die Karte es beim Backen des Fahrzeug-Navmeshes ausspart
## (Gruppe `vehicle_nav_blockers`). Luftfahrzeuge und Gebäude ignorieren Wasser.

## Physikebene (1-basiert) für Sperren, die nur Bodenfahrzeuge betreffen.
const VEHICLE_BLOCKER_LAYER := 5
const NAV_BLOCKER_GROUP := &"vehicle_nav_blockers"
## Alle Wasserflächen (z. B. für die Minikarte).
const WATER_GROUP := &"water_bodies"
const WaterShader := preload("res://src/world/water/water.gdshader")

## Ausdehnung in x/z (m).
@export var size: Vector2 = Vector2(20, 14)
## Höhe der Wasseroberfläche relativ zum Knoten.
@export var surface_height: float = 0.06
## Tempofaktor für watende Soldaten.
@export_range(0.1, 1.0) var wade_factor: float = 0.5
@export var blocks_vehicles: bool = true
## Tiefes Wasser: eine Sperre auf Ebene 1 hält auch Soldaten ab. Liegt das Wasser unter dem Navigationsknoten der
## Karte, spart das Navmesh die Fläche dann für alle aus (Fluss außerhalb von Brücken und Furten).
@export var blocks_infantry: bool = false
## Oberkante der Soldatensperre über der Wasseroberfläche (m).
@export var infantry_blocker_height: float = 2.4
## Tiefe des Wassers unter der Oberfläche (für die Sperre).
@export var depth: float = 3.0
## Weicher, ausgefranster Rechteckrand. Aus bei Abschnitten, die an weitere Wasserflächen stoßen (Fluss).
@export var soft_edges: bool = true

var _units_inside: Array[Unit] = []


func _ready() -> void:
	monitoring = true
	monitorable = false
	_build()
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	add_to_group(WATER_GROUP)
	if blocks_vehicles:
		add_to_group(NAV_BLOCKER_GROUP)


func _exit_tree() -> void:
	for unit in _units_inside:
		if is_instance_valid(unit):
			unit.terrain_speed_factor = 1.0
	_units_inside.clear()


## Tempofaktor einer Einheit im Wasser: nur Infanterie wird gebremst.
static func speed_factor_for(data: UnitData, wade: float) -> float:
	if data == null or data.is_vehicle or data.is_aircraft or data.is_structure:
		return 1.0
	return wade


## Umriss der Wasserfläche in Weltkoordinaten (für das Fahrzeug-Navmesh).
func get_obstruction_outline() -> PackedVector3Array:
	var half := Vector3(size.x * 0.5, 0.0, size.y * 0.5)
	var outline := PackedVector3Array()
	for corner in [Vector3(-half.x, 0, -half.z), Vector3(half.x, 0, -half.z), Vector3(half.x, 0, half.z),
			Vector3(-half.x, 0, half.z)]:
		outline.append(global_transform * corner)
	return outline


## Liegt der Punkt (Welt) über der Wasserfläche?
func contains_point(world_point: Vector3) -> bool:
	var local := to_local(world_point)
	return absf(local.x) <= size.x * 0.5 and absf(local.z) <= size.y * 0.5


func _build() -> void:
	var surface := MeshInstance3D.new()
	surface.name = "Surface"
	var plane := PlaneMesh.new()
	plane.size = size
	plane.subdivide_width = int(size.x / 2.0)
	plane.subdivide_depth = int(size.y / 2.0)
	surface.mesh = plane
	var material := ShaderMaterial.new()
	material.shader = WaterShader
	material.set_shader_parameter("size", size)
	material.set_shader_parameter("soft_edges", soft_edges)
	surface.material_override = material
	surface.position.y = surface_height
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(surface)

	var area_shape := CollisionShape3D.new()
	area_shape.name = "Area"
	var box := BoxShape3D.new()
	box.size = Vector3(size.x, 3.0, size.y)
	area_shape.shape = box
	area_shape.position.y = 1.0
	add_child(area_shape)

	if blocks_vehicles:
		var blocker := StaticBody3D.new()
		blocker.name = "VehicleBlocker"
		blocker.collision_layer = 0
		blocker.collision_mask = 0
		blocker.set_collision_layer_value(VEHICLE_BLOCKER_LAYER, true)
		var blocker_shape := CollisionShape3D.new()
		var blocker_box := BoxShape3D.new()
		blocker_box.size = Vector3(size.x, 4.0, size.y)
		blocker_shape.shape = blocker_box
		blocker_shape.position.y = 2.0
		blocker.add_child(blocker_shape)
		add_child(blocker)

	if blocks_infantry:
		var wall := StaticBody3D.new()
		wall.name = "InfantryBlocker"
		var wall_shape := CollisionShape3D.new()
		var wall_box := BoxShape3D.new()
		wall_box.size = Vector3(size.x, depth + infantry_blocker_height, size.y)
		wall_shape.shape = wall_box
		wall_shape.position.y = surface_height + (infantry_blocker_height - depth) * 0.5
		wall.add_child(wall_shape)
		add_child(wall)


func _on_body_entered(body: Node3D) -> void:
	var unit := body as Unit
	if unit == null or unit in _units_inside:
		return
	_units_inside.append(unit)
	unit.terrain_speed_factor = speed_factor_for(unit.data, wade_factor)


func _on_body_exited(body: Node3D) -> void:
	var unit := body as Unit
	if unit == null:
		return
	_units_inside.erase(unit)
	unit.terrain_speed_factor = 1.0
