class_name VegetationScatter
extends Node3D
## Streut Vegetation per MultiMesh (AP 4.5): Gras, Büsche, Nadel- und Laubbäume.
##
## Positionen sind über `scatter_seed` reproduzierbar und meiden `exclusions` (Basen, Wege,
## Nachschubpunkte). Die Dichte kommt aus den Grafikoptionen (`vegetation_density`), die
## Sichtweite (`visibility_end`) blendet ferne Instanzen aus. Vegetation hat keine Kollision.

enum Kind { GRASS, BUSH, CONIFER, BROADLEAF }

const VegetationShader := preload("res://src/world/vegetation/vegetation.gdshader")

@export var kind: Kind = Kind.GRASS
## Streufläche in Weltkoordinaten (x/z).
@export var area: Rect2 = Rect2(-100, -100, 200, 200)
## Anzahl bei voller Dichte.
@export var count: int = 400
@export var scatter_seed: int = 1
## Flächen ohne Vegetation.
@export var exclusions: Array[Rect2] = []
@export var min_scale: float = 0.8
@export var max_scale: float = 1.3
## Ab dieser Entfernung (m) werden Instanzen ausgeblendet (0 = nie).
@export var visibility_end: float = 0.0
## Gelände, dessen Höhe genutzt wird (leer = y 0).
@export var terrain_path: NodePath

var _instances: Array[MultiMeshInstance3D] = []


func _ready() -> void:
	build()
	var settings := get_node_or_null("/root/Settings")
	if settings != null and settings.has_signal("graphics_changed"):
		settings.graphics_changed.connect(func(_s: Variant) -> void: build())


## Reproduzierbare Streupunkte in `area`, die keine Ausschlussfläche treffen.
static func scatter_points(seed_value: int, rect: Rect2, amount: int, excluded: Array[Rect2]) -> PackedVector2Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var points := PackedVector2Array()
	var attempts := 0
	while points.size() < amount and attempts < amount * 4:
		attempts += 1
		var point := Vector2(rng.randf_range(rect.position.x, rect.end.x), rng.randf_range(rect.position.y, rect.end.y))
		if _is_excluded(point, excluded):
			continue
		points.append(point)
	return points


## Anzahl nach Grafikdichte.
static func scaled_count(base_count: int, density: float) -> int:
	return maxi(0, roundi(base_count * maxf(density, 0.0)))


## Aktuelle Dichte aus den Grafikoptionen (1.0 ohne Settings-Autoload).
func current_density() -> float:
	var settings := get_node_or_null("/root/Settings")
	if settings == null:
		return 1.0
	return float(settings.graphics.values().get("vegetation_density", 1.0))


## Baut alle MultiMeshes neu.
func build() -> void:
	for instance in _instances:
		instance.queue_free()
	_instances.clear()
	var points := scatter_points(scatter_seed, area, scaled_count(count, current_density()), exclusions)
	var terrain: Terrain = null
	if not terrain_path.is_empty():
		terrain = get_node_or_null(terrain_path) as Terrain
	var rng := RandomNumberGenerator.new()
	rng.seed = scatter_seed * 7919 + 13
	var transforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	for point in points:
		var y := terrain.height_at(point.x, point.y) if terrain != null else 0.0
		var scale_value := rng.randf_range(min_scale, max_scale)
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * scale_value)
		transforms.append(Transform3D(basis, Vector3(point.x, y, point.y)))
		var tint := rng.randf_range(0.82, 1.12)
		colors.append(Color(tint, tint, tint * rng.randf_range(0.9, 1.0)))
	for part in _parts():
		_instances.append(_make_instance(part["mesh"], part["color"], part["wind"], transforms, colors))


## Gesamtzahl gestreuter Pflanzen (für Tests und Statistik).
func get_instance_count() -> int:
	return _instances[0].multimesh.instance_count if not _instances.is_empty() else 0


static func _is_excluded(point: Vector2, excluded: Array[Rect2]) -> bool:
	for rect in excluded:
		if rect.has_point(point):
			return true
	return false


func _make_instance(mesh: Mesh, color: Color, wind: float, transforms: Array[Transform3D],
		colors: Array[Color]) -> MultiMeshInstance3D:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = mesh
	multimesh.instance_count = transforms.size()
	for i in transforms.size():
		multimesh.set_instance_transform(i, transforms[i])
		multimesh.set_instance_color(i, colors[i])
	var material := ShaderMaterial.new()
	material.shader = VegetationShader
	material.set_shader_parameter("albedo", color)
	material.set_shader_parameter("wind_strength", wind)
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if kind == Kind.GRASS \
		else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if visibility_end > 0.0:
		instance.visibility_range_end = visibility_end
		instance.visibility_range_end_margin = visibility_end * 0.1
		instance.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	add_child(instance)
	return instance


## Teile je Art: Mesh, Grundfarbe, Windstärke.
func _parts() -> Array[Dictionary]:
	match kind:
		Kind.BUSH:
			return [{"mesh": VegetationMeshes.bush(), "color": Color(0.16, 0.26, 0.08), "wind": 0.04}]
		Kind.CONIFER:
			return [
				{"mesh": VegetationMeshes.trunk(3.0, 0.22), "color": Color(0.24, 0.17, 0.11), "wind": 0.0},
				{"mesh": VegetationMeshes.conifer_crown(), "color": Color(0.07, 0.17, 0.08), "wind": 0.03},
			]
		Kind.BROADLEAF:
			return [
				{"mesh": VegetationMeshes.trunk(3.6, 0.28), "color": Color(0.28, 0.21, 0.14), "wind": 0.0},
				{"mesh": VegetationMeshes.broadleaf_crown(), "color": Color(0.17, 0.30, 0.09), "wind": 0.05},
			]
		_:
			return [{"mesh": VegetationMeshes.grass_tuft(), "color": Color(0.24, 0.36, 0.11), "wind": 0.12}]
