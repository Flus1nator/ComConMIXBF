class_name Terrain
extends StaticBody3D
## Höhenfeld-Gelände (AP 4.4): prozedurales Gitter mit Hügeln rund um das Spielfeld und
## Shader-Überblendung von Gras, Erde und Fels nach Steigung und Höhe.
##
## Das Spielfeld innen bleibt flach (`playfield_amplitude` = 0), damit Navmesh und Spiellogik
## unverändert bleiben. Spätere Karten (Phase 4, Block S) setzen eigene Werte. Mit `hole_half_extent`
## wird die Mitte ausgespart, wenn die Karte dort schon einen eigenen Boden hat.

const TerrainMaterial := preload("res://src/world/terrain/terrain_material.tres")

## Kantenlänge des Geländes in Metern.
@export var size: float = 640.0
## Gitterpunkte je Seite.
@export_range(9, 513) var resolution: int = 161
## Höhe der Randhügel in Metern.
@export var amplitude: float = 30.0
## Wellenhöhe im Spielfeld (0 = flach).
@export var playfield_amplitude: float = 0.0
## Halbe Kantenlänge des flachen Spielfelds.
@export var inner_half_extent: float = 104.0
## Breite des Übergangs vom Spielfeld zu den Hügeln.
@export var ramp: float = 50.0
## Halbe Kantenlänge der Aussparung in der Mitte (0 = keine).
@export var hole_half_extent: float = 0.0
@export var noise_seed: int = 7
@export var noise_frequency: float = 0.006
@export var with_collision: bool = true
## Ab dieser Höhe (m) liegt Schnee (sehr hoch = kein Schnee).
@export var snow_height: float = 9999.0
## Geländeformen (siehe TerrainMath.apply_features), z. B. ebene Basen, Flussbett, Plateaus.
var features: Array = []

var _noise := FastNoiseLite.new()
var _mesh_instance: MeshInstance3D


func _ready() -> void:
	build()


## Erzeugt Mesh und Kollision neu aus den Exportwerten.
func build() -> void:
	_noise.seed = noise_seed
	_noise.frequency = noise_frequency
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	_noise.fractal_octaves = 5
	for child in get_children():
		child.free()
	var heights := _sample_heights()
	_mesh_instance = MeshInstance3D.new()
	_mesh_instance.name = "Mesh"
	var mesh := _build_mesh(heights)
	_mesh_instance.mesh = mesh
	_mesh_instance.material_override = TerrainMaterial
	if snow_height < 9000.0:
		var material := TerrainMaterial.duplicate() as ShaderMaterial
		material.set_shader_parameter("snow_height", snow_height)
		_mesh_instance.material_override = material
	add_child(_mesh_instance)
	if with_collision:
		add_child(_build_collision(mesh))


## Geländehöhe an der Weltposition (x, z), auch für Streuobjekte.
func height_at(x: float, z: float) -> float:
	var local := to_local(Vector3(x, 0.0, z)) if is_inside_tree() else Vector3(x, 0.0, z)
	return _shaped_height(local.x, local.z)


func _shaped_height(x: float, z: float) -> float:
	var h := TerrainMath.height(_noise.get_noise_2d(x, z), x, z, amplitude, playfield_amplitude, inner_half_extent, ramp)
	return TerrainMath.apply_features(h, x, z, features) if not features.is_empty() else h


## Abstand zweier Gitterpunkte in Metern.
func cell_size() -> float:
	return size / float(resolution - 1)


## Das erzeugte Mesh (für Tests).
func get_mesh() -> Mesh:
	return _mesh_instance.mesh if _mesh_instance != null else null


func _sample_heights() -> PackedFloat32Array:
	var heights := PackedFloat32Array()
	heights.resize(resolution * resolution)
	var half := size * 0.5
	var cell := cell_size()
	for iz in resolution:
		for ix in resolution:
			var x := -half + ix * cell
			var z := -half + iz * cell
			heights[iz * resolution + ix] = _shaped_height(x, z)
	return heights


func _height(heights: PackedFloat32Array, ix: int, iz: int) -> float:
	return heights[clampi(iz, 0, resolution - 1) * resolution + clampi(ix, 0, resolution - 1)]


func _build_mesh(heights: PackedFloat32Array) -> ArrayMesh:
	var half := size * 0.5
	var cell := cell_size()
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	for iz in resolution:
		for ix in resolution:
			vertices.append(Vector3(-half + ix * cell, _height(heights, ix, iz), -half + iz * cell))
			normals.append(TerrainMath.normal_from_heights(_height(heights, ix - 1, iz), _height(heights, ix + 1, iz),
				_height(heights, ix, iz - 1), _height(heights, ix, iz + 1), cell))
			uvs.append(Vector2(float(ix), float(iz)) / float(resolution - 1))
	var indices := PackedInt32Array()
	for iz in resolution - 1:
		for ix in resolution - 1:
			if _in_hole(vertices[iz * resolution + ix], vertices[(iz + 1) * resolution + ix + 1]):
				continue
			var a := iz * resolution + ix
			var b := a + 1
			var c := a + resolution
			var d := c + 1
			indices.append_array([a, b, c, b, d, c])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _in_hole(corner_a: Vector3, corner_b: Vector3) -> bool:
	if hole_half_extent <= 0.0:
		return false
	return maxf(absf(corner_a.x), absf(corner_a.z)) <= hole_half_extent \
		and maxf(absf(corner_b.x), absf(corner_b.z)) <= hole_half_extent


func _build_collision(mesh: ArrayMesh) -> CollisionShape3D:
	# Dreiecksnetz statt HeightMapShape3D: braucht keine ungleichmäßige Skalierung und spart die Aussparung aus.
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = mesh.create_trimesh_shape()
	return collision
