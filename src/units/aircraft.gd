class_name Aircraft
extends Unit
## Gemeinsame Basis für Luftfahrzeuge (Hubschrauber, Kampfjet): misst die Höhe über Grund.


## Höhe über Grund (Strahl nach unten, ignoriert sich selbst). Ohne Boden: Weltposition y.
func get_altitude() -> float:
	if not is_inside_tree():
		return global_position.y
	var from := global_position + Vector3.UP * 0.2
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 500.0)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return global_position.y
	return maxf(global_position.y - (hit["position"] as Vector3).y, 0.0)
