class_name FormationMath
extends RefCounted
## Formationsrechnung für Gruppenbefehle (testbar ohne Szene).


## Versätze für `count` Einheiten in einem Raster um das Ziel.
## facing: Blickrichtung der Formation (waagerecht); die erste Reihe steht vorne.
static func grid_offsets(count: int, spacing: float, facing: Vector3) -> Array[Vector3]:
	var result: Array[Vector3] = []
	if count <= 0:
		return result
	var columns := int(ceil(sqrt(float(count))))
	var rows := int(ceil(float(count) / columns))
	var forward := Vector3(facing.x, 0.0, facing.z)
	forward = Vector3.FORWARD if forward.length_squared() < 0.0001 else forward.normalized()
	var right := forward.cross(Vector3.UP).normalized()
	for i in count:
		var row := int(i / float(columns))
		var column := i % columns
		# Letzte Reihe ggf. kürzer: trotzdem mittig ausrichten.
		var in_row := mini(columns, count - row * columns)
		var x := (column - (in_row - 1) * 0.5) * spacing
		var z := ((rows - 1) * 0.5 - row) * spacing
		result.append(right * x + forward * z)
	return result


## Schwerpunkt (Mittelwert) von Positionen.
static func centroid(positions: Array) -> Vector3:
	if positions.is_empty():
		return Vector3.ZERO
	var sum := Vector3.ZERO
	for p in positions:
		sum += p
	return sum / positions.size()


## Zielpunkte für eine Gruppe: die Formation schaut vom Gruppenschwerpunkt zum Ziel.
## Einheiten werden den Plätzen nach Reihenfolge zugeordnet.
static func formation_targets(unit_positions: Array, target: Vector3, spacing: float) -> Array[Vector3]:
	var facing := target - centroid(unit_positions)
	var result: Array[Vector3] = []
	for offset in grid_offsets(unit_positions.size(), spacing, facing):
		result.append(target + offset)
	return result
