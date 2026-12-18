class_name PlacementRules
extends RefCounted
## Regeln für das Platzieren neuer Gebäude (reine Logik, testbar).
## Hindernisse prüft der BuildingPlacer per Physikabfrage; hier stehen Raster, Kartengrenze und Baureichweite.

const GRID_SIZE := 2.0
## Halbe Kartenbreite abzüglich Randmauer.
const MAP_HALF_EXTENT := 98.0
## Höchste erlaubte Bodenhöhe (nur ebenes Gelände, nicht auf dem Hügel).
const MAX_GROUND_HEIGHT := 0.5


## Rastet einen Punkt auf das Bauraster ein (Höhe bleibt).
static func snap(point: Vector3, grid: float = GRID_SIZE) -> Vector3:
	return Vector3(snappedf(point.x, grid), point.y, snappedf(point.z, grid))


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
	if not in_bounds(center, size):
		return "Außerhalb der Karte"
	if not near_own_base(center, own_building_positions, radius):
		return "Zu weit von der eigenen Basis"
	if blocked:
		return "Platz ist belegt"
	return ""
