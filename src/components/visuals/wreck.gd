class_name Wreck
extends Node3D
## Wrack eines zerstörten Fahrzeugs oder Trümmer eines Gebäudes (AP 4.8, 4.10). Reine Darstellung ohne
## Kollision: qualmt, sinkt nach `LIFETIME` Sekunden in den Boden und verschwindet.

const LIFETIME := 40.0
const SINK_TIME := 6.0
const BURNT_COLOR := Color(0.07, 0.065, 0.06)

var _age: float = 0.0
var _sink_depth: float = 2.0


## Ausgebrannte Kopie aller sichtbaren Meshes von `source` (ohne Auswahlring und Anzeigen).
static func from_unit(source: Node3D, holder: Node) -> Wreck:
	var wreck := Wreck.new()
	wreck.name = "Wreck_%s" % source.name
	holder.add_child(wreck)
	wreck.global_transform = source.global_transform
	var material := burnt_material()
	for mesh_instance in visible_meshes(source):
		var copy := MeshInstance3D.new()
		copy.mesh = mesh_instance.mesh
		copy.material_override = material
		wreck.add_child(copy)
		copy.global_transform = mesh_instance.global_transform
	wreck._add_smoke(3.0)
	return wreck


## Trümmerhaufen für ein Gebäude der Größe `size`.
static func rubble(holder: Node, at: Transform3D, size: Vector3, seed_value: int) -> Wreck:
	var wreck := Wreck.new()
	wreck.name = "Rubble"
	holder.add_child(wreck)
	wreck.global_transform = at
	wreck._sink_depth = size.y * 0.5
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.32, 0.3, 0.28)
	material.roughness = 1.0
	for i in 14:
		var chunk := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(rng.randf_range(0.6, 2.2), rng.randf_range(0.3, 1.2), rng.randf_range(0.6, 2.2))
		box.material = material
		chunk.mesh = box
		chunk.position = Vector3(rng.randf_range(-0.45, 0.45) * size.x, box.size.y * 0.4,
			rng.randf_range(-0.45, 0.45) * size.z)
		chunk.rotation = Vector3(rng.randf_range(-0.4, 0.4), rng.randf() * TAU, rng.randf_range(-0.4, 0.4))
		wreck.add_child(chunk)
	wreck._add_smoke(maxf(size.x, size.z))
	return wreck


## Alle sichtbaren MeshInstance3D unter `root`, ohne Auswahlring und Statusanzeigen.
static func visible_meshes(root: Node) -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	for child in root.get_children():
		if child.name == &"SelectionRing" or child is StatusMarkers:
			continue
		if child is MeshInstance3D and (child as MeshInstance3D).visible and (child as MeshInstance3D).mesh != null:
			result.append(child)
		result.append_array(visible_meshes(child))
	return result


## Material für ausgebrannte Teile.
static func burnt_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = BURNT_COLOR
	material.roughness = 0.95
	material.metallic = 0.3
	return material


func _process(delta: float) -> void:
	_age += delta
	if _age > LIFETIME:
		position.y -= _sink_depth / SINK_TIME * delta
		if _age > LIFETIME + SINK_TIME:
			queue_free()


func _add_smoke(width: float) -> void:
	var stages := DamageStages.new()
	stages.object_size = width
	add_child(stages)
	stages.position.y = 1.0
	stages.set_ratio(0.1)
