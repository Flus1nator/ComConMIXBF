class_name TestMap
extends GameMap
## Testkarte aus Phase 1 (200 × 200 m) mit Hügel in der Mitte, zwei Teichen und Randhügeln.

## Halbe Kantenlänge und Höhe des Hügelplateaus in der Mitte.
const PLATEAU_HALF := 15.0
const PLATEAU_HEIGHT := 4.0


## Bodenhöhe: das Plateau in der Mitte, sonst flach.
func ground_height(x: float, z: float) -> float:
	return PLATEAU_HEIGHT if absf(x) <= PLATEAU_HALF and absf(z) <= PLATEAU_HALF else 0.0


## Geländer an den Hügelrampen: Ohne sie verbindet die Wegfindung die Rampenseite nahe dem Fuß mit dem Boden,
## und Einheiten versuchen seitlich über die Kante zu steigen.
func _build_layout() -> void:
	var hill := navigation_region.get_node_or_null("CentralHill")
	if hill == null:
		return
	for ramp in hill.get_children():
		if not String(ramp.name).begins_with("Ramp"):
			continue
		var shape := ramp.get_node("Collision") as CollisionShape3D
		var size := (shape.shape as BoxShape3D).size
		var mesh := (ramp.get_node("Mesh") as MeshInstance3D)
		for side in [-1.0, 1.0]:
			var rail_position := Vector3(side * (size.x * 0.5 - 0.25), size.y * 0.5 + 0.45, 0.0)
			var rail_size := Vector3(0.5, 0.9, size.z)
			var rail_mesh := MeshInstance3D.new()
			rail_mesh.name = "Rail%s" % ("L" if side < 0 else "R")
			var box := BoxMesh.new()
			box.size = rail_size
			box.material = (mesh.mesh as BoxMesh).material
			rail_mesh.mesh = box
			rail_mesh.position = rail_position
			ramp.add_child(rail_mesh)
			var rail_shape := CollisionShape3D.new()
			rail_shape.name = "RailShape%s" % ("L" if side < 0 else "R")
			var box_shape := BoxShape3D.new()
			box_shape.size = rail_size
			rail_shape.shape = box_shape
			rail_shape.position = rail_position
			ramp.add_child(rail_shape)
