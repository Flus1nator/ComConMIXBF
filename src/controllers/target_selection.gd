class_name TargetSelection
extends RefCounted
## Zielwahl der KI als reine Logik (Architekturregel 8).


## Index des nächsten Kandidaten innerhalb von max_range, für den line_of_sight(index)
## true liefert; -1, wenn keiner passt. Sichtprüfung nur für Kandidaten in Reichweite,
## nächste zuerst (Raycasts sind teurer als Abstände).
static func pick_nearest(origin: Vector3, positions: Array[Vector3], max_range: float,
		line_of_sight: Callable) -> int:
	var order: Array[int] = []
	for i in positions.size():
		if origin.distance_squared_to(positions[i]) <= max_range * max_range:
			order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool:
		return origin.distance_squared_to(positions[a]) < origin.distance_squared_to(positions[b]))
	for i in order:
		if line_of_sight.call(i):
			return i
	return -1


## Winkel in Grad zwischen Blickrichtung und Richtung zum Ziel (nur waagerecht).
static func yaw_error_degrees(facing: Vector3, to_target: Vector3) -> float:
	var a := Vector2(facing.x, facing.z)
	var b := Vector2(to_target.x, to_target.z)
	if a.length_squared() < 0.000001 or b.length_squared() < 0.000001:
		return 180.0
	return rad_to_deg(absf(a.angle_to(b)))


## Neigung (Bogenmaß, positiv = nach oben), um von origin auf target zu zielen.
static func pitch_to(origin: Vector3, target: Vector3) -> float:
	var to := target - origin
	return atan2(to.y, Vector2(to.x, to.z).length())
