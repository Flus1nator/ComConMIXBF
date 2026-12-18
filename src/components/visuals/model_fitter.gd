class_name ModelFitter
extends RefCounted
## Setzt ein importiertes 3D-Modell (glTF) passend in eine Einheit (AP 4.7–4.9): drehen, auf Zielgröße skalieren,
## mittig auf den Boden stellen. Modelle aus verschiedenen Quellen haben unterschiedliche Maßstäbe und Achsen;
## die Werte dafür stehen in UnitData (model_length, model_yaw_degrees), nicht im Code.


## Begrenzungsbox aller Meshes unter `root` im Raum von `space`.
static func combined_aabb(root: Node, space: Node3D) -> AABB:
	var result := AABB()
	var first := true
	for mesh in meshes_under(root):
		var box := space.global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb()
		result = box if first else result.merge(box)
		first = false
	return result


## Alle MeshInstance3D unter `root` (einschließlich).
static func meshes_under(root: Node) -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	if root is MeshInstance3D and (root as MeshInstance3D).mesh != null:
		result.append(root)
	for child in root.get_children():
		result.append_array(meshes_under(child))
	return result


## Transformation, die eine Box `box` (nach Drehung um `yaw`) auf `target_length` (längste waagrechte Seite,
## oder Höhe, wenn `by_height`) bringt, waagrecht zentriert und mit der Unterseite auf y = 0.
static func fit_transform(box: AABB, target_length: float, yaw_degrees: float, by_height: bool = false) -> Transform3D:
	var basis := Basis(Vector3.UP, deg_to_rad(yaw_degrees))
	var rotated := Transform3D(basis, Vector3.ZERO) * box
	var reference := rotated.size.y if by_height else maxf(rotated.size.x, rotated.size.z)
	var scale := target_length / maxf(reference, 0.0001)
	var scaled := Transform3D(basis.scaled(Vector3.ONE * scale), Vector3.ZERO) * box
	var center := scaled.get_center()
	return Transform3D(basis.scaled(Vector3.ONE * scale), Vector3(-center.x, -scaled.position.y, -center.z))


## Hängt `model` unter einen neuen Knoten „Model“ von `owner_node` und passt ihn ein. Gibt die Box im Raum von
## `owner_node` zurück.
static func attach(owner_node: Node3D, model: Node3D, target_length: float, yaw_degrees: float,
		by_height: bool = false) -> AABB:
	var holder := Node3D.new()
	holder.name = "Model"
	owner_node.add_child(holder)
	holder.add_child(model)
	model.transform = Transform3D.IDENTITY
	var raw := combined_aabb(model, holder)
	model.transform = fit_transform(raw, target_length, yaw_degrees, by_height)
	return combined_aabb(model, owner_node)


## Halbtransparente Teamfarbe über allen Meshes, damit Freund und Feind trotz echter Texturen erkennbar bleiben.
static func apply_team_overlay(root: Node, color: Color, strength: float = 0.35) -> void:
	var overlay := StandardMaterial3D.new()
	overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	overlay.albedo_color = Color(color.r, color.g, color.b, strength)
	overlay.roughness = 0.8
	for mesh in meshes_under(root):
		mesh.material_overlay = overlay
