class_name PlacementRules
extends RefCounted
## Regeln für das Platzieren neuer Gebäude (reine Logik, testbar).
## Hindernisse prüft der BuildingPlacer per Physikabfrage; hier stehen Raster, Kartengrenze und Baureichweite.

const GRID_SIZE := 2.0
## Halbe Kartenbreite abzüglich Randmauer.
const MAP_HALF_EXTENT := 98.0

## Bebaubare Fläche der aktuellen Karte (setzt die Partie aus `GameMap.get_bounds()`, AP 4.15).
static var map_bounds: Rect2 = Rect2(-MAP_HALF_EXTENT, -MAP_HALF_EXTENT, 2.0 * MAP_HALF_EXTENT, 2.0 * MAP_HALF_EXTENT)
## Höchste erlaubte Bodenhöhe (nur ebenes Gelände, nicht auf dem Hügel).
const MAX_GROUND_HEIGHT := 0.5


## Rastet einen Punkt auf das Bauraster ein (Höhe bleibt).
static func snap(point: Vector3, grid: float = GRID_SIZE) -> Vector3:
	return Vector3(snappedf(point.x, grid), point.y, snappedf(point.z, grid))


## Liegt die Grundfläche vollständig in `rect` (x/z)?
static func in_rect(center: Vector3, size: Vector3, rect: Rect2) -> bool:
	return center.x - size.x * 0.5 >= rect.position.x and center.x + size.x * 0.5 <= rect.end.x \
		and center.z - size.z * 0.5 >= rect.position.y and center.z + size.z * 0.5 <= rect.end.y


## Liegt die Grundfläche vollständig innerhalb der Karte?
static func in_bounds(center: Vector3, size: Vector3, half_extent: float = MAP_HALF_EXTENT) -> bool:
	return absf(center.x) + size.x * 0.5 <= half_extent and absf(center.z) + size.z * 0.5 <= half_extent


## Liegt der Punkt in Baureichweite eines eigenen Gebäudes?
static func near_own_base(center: Vector3, own_building_positions: Array[Vector3], radius: float) -> bool:
	for position in own_building_positions:
		if Vector2(position.x - center.x, position.z - center.z).length() <= radius:
			return true
	return false


## Würde eine Grundfläche (achsparallel, um `margin` vergrößert) einen dieser Ausgangspunkte zustellen?
## So kann kein Gebäude mehr direkt vor dem Tor einer Kaserne oder Fabrik stehen.
static func blocks_exit(center: Vector3, size: Vector3, exit_points: Array[Vector3], margin: float = 1.5) -> bool:
	var half_x := size.x * 0.5 + margin
	var half_z := size.z * 0.5 + margin
	for point in exit_points:
		if absf(point.x - center.x) <= half_x and absf(point.z - center.z) <= half_z:
			return true
	return false


## Grund, warum nicht gebaut werden kann ("" = alles in Ordnung).
static func problem(center: Vector3, size: Vector3, own_building_positions: Array[Vector3], radius: float,
		blocked: bool, can_afford: bool) -> String:
	if not can_afford:
		return "Nicht genug Geld"
	if center.y > MAX_GROUND_HEIGHT:
		return "Nur auf ebenem Boden"
	if not in_rect(center, size, map_bounds):
		return "Außerhalb der Karte"
	if not near_own_base(center, own_building_positions, radius):
		return "Zu weit von der eigenen Basis"
	if blocked:
		return "Platz ist belegt"
	return ""
