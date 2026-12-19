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
## Die Plätze werden so verteilt, dass jede Einheit ihre Lage in der Gruppe behält (vorne bleibt vorne,
## links bleibt links). So kreuzen sich die Wege nicht und niemand läuft quer durch die Gruppe.
## Rückgabe in der Reihenfolge von `unit_positions`.
static func formation_targets(unit_positions: Array, target: Vector3, spacing: float) -> Array[Vector3]:
	var facing := target - centroid(unit_positions)
	var offsets := grid_offsets(unit_positions.size(), spacing, facing)
	var order := slot_order(unit_positions, facing)
	var slots: Array[Vector3] = []
	for offset in offsets:
		slots.append(target + offset)
	uncross(unit_positions, slots, order)
	var result: Array[Vector3] = []
	result.resize(unit_positions.size())
	for slot in order.size():
		result[order[slot]] = slots[slot]
	return result


## Verbessert eine Zuordnung (order[platz] = Einheit) durch Tauschen von Paaren, solange der gesamte Laufweg
## kürzer wird. Danach kreuzen sich keine zwei Wege mehr (zwei kreuzende Wege zu tauschen ist immer kürzer).
static func uncross(unit_positions: Array, slots: Array[Vector3], order: Array[int], max_passes: int = 12) -> void:
	for _pass in max_passes:
		var improved := false
		for a in order.size():
			for b in range(a + 1, order.size()):
				var pa: Vector3 = unit_positions[order[a]]
				var pb: Vector3 = unit_positions[order[b]]
				var now := _flat_distance(pa, slots[a]) + _flat_distance(pb, slots[b])
				var swapped := _flat_distance(pa, slots[b]) + _flat_distance(pb, slots[a])
				if swapped < now - 0.001:
					var keep := order[a]
					order[a] = order[b]
					order[b] = keep
					improved = true
		if not improved:
			return


static func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Ordnet Einheiten den Rasterplätzen von `grid_offsets` zu: Rückgabe[platz] = Index der Einheit.
## Die vordersten Einheiten (in Blickrichtung) bekommen die erste Reihe, innerhalb einer Reihe von links nach rechts.
static func slot_order(unit_positions: Array, facing: Vector3) -> Array[int]:
	var count := unit_positions.size()
	var result: Array[int] = []
	if count == 0:
		return result
	var forward := Vector3(facing.x, 0.0, facing.z)
	forward = Vector3.FORWARD if forward.length_squared() < 0.0001 else forward.normalized()
	var right := forward.cross(Vector3.UP).normalized()
	var indices: Array = range(count)
	indices.sort_custom(func(a: int, b: int) -> bool:
		return (unit_positions[a] as Vector3).dot(forward) > (unit_positions[b] as Vector3).dot(forward))
	var columns := int(ceil(sqrt(float(count))))
	var start := 0
	while start < count:
		var row: Array = indices.slice(start, mini(start + columns, count))
		row.sort_custom(func(a: int, b: int) -> bool:
			return (unit_positions[a] as Vector3).dot(right) < (unit_positions[b] as Vector3).dot(right))
		for index: int in row:
			result.append(index)
		start += columns
	return result


## Formationsabstand für eine Gruppe: groß genug für die breiteste Einheit (Radius in m) plus Lücke.
static func spacing_for(radii: Array, min_spacing: float, gap: float = 1.2) -> float:
	var widest := 0.0
	for r: float in radii:
		widest = maxf(widest, r)
	return maxf(min_spacing, widest * 2.0 + gap)


## Zielpunkte für gemischte Gruppen: Fußtruppen (Radius unter `large_radius`) stehen vorne am Ziel, Fahrzeuge
## mit eigenem, größerem Abstand dahinter. So parken Panzer nicht zwischen Soldaten. Reihenfolge wie `unit_positions`.
static func mixed_formation_targets(unit_positions: Array, radii: Array, target: Vector3, min_spacing: float,
		large_radius: float = 1.0) -> Array[Vector3]:
	var small: Array[int] = []
	var large: Array[int] = []
	for i in unit_positions.size():
		if float(radii[i]) < large_radius:
			small.append(i)
		else:
			large.append(i)
	var result: Array[Vector3] = []
	result.resize(unit_positions.size())
	if small.is_empty() or large.is_empty():
		var spacing := spacing_for(radii, min_spacing)
		var all := formation_targets(unit_positions, target, spacing)
		for i in all.size():
			result[i] = all[i]
		return result
	var facing := target - centroid(unit_positions)
	var forward := Vector3(facing.x, 0.0, facing.z)
	forward = Vector3.FORWARD if forward.length_squared() < 0.0001 else forward.normalized()
	var small_radii: Array = small.map(func(i: int) -> float: return float(radii[i]))
	var large_radii: Array = large.map(func(i: int) -> float: return float(radii[i]))
	var small_spacing := spacing_for(small_radii, min_spacing)
	var large_spacing := spacing_for(large_radii, min_spacing)
	var small_depth := _depth(small.size(), small_spacing)
	var large_depth := _depth(large.size(), large_spacing)
	var large_center := target - forward * (small_depth * 0.5 + large_depth * 0.5 + large_spacing)
	var small_targets := formation_targets(small.map(func(i: int) -> Vector3: return unit_positions[i]),
		target, small_spacing)
	var large_targets := formation_targets(large.map(func(i: int) -> Vector3: return unit_positions[i]),
		large_center, large_spacing)
	for k in small.size():
		result[small[k]] = small_targets[k]
	for k in large.size():
		result[large[k]] = large_targets[k]
	return result


## Tiefe (m) eines Rasters von `count` Einheiten: Abstand zwischen erster und letzter Reihe.
static func _depth(count: int, spacing: float) -> float:
	if count <= 0:
		return 0.0
	var columns := int(ceil(sqrt(float(count))))
	var rows := int(ceil(float(count) / columns))
	return (rows - 1) * spacing
