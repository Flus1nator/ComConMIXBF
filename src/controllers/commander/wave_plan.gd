class_name WavePlan
extends RefCounted
## Angriffswellen und Verteidigung des KI-Kommandanten (reine Logik, testbar).

const MAX_WAVE := 12
## Ab diesem Abstand (m) zu einem eigenen Gebäude gilt ein Feind als Angriff auf die Basis.
const BASE_THREAT_RADIUS := 40.0


## Größe der nächsten Welle nach `elapsed` Sekunden (wächst mit der Zeit, je nach Schwierigkeit).
static func wave_size(elapsed: float, level: MatchSettings.Difficulty) -> int:
	var base: int = [3, 4, 5][level]
	var seconds_per_extra: float = [150.0, 100.0, 70.0][level]
	return mini(base + floori(maxf(elapsed, 0.0) / seconds_per_extra), MAX_WAVE)


## Nächstes Angriffsziel: der dem eigenen HQ nächste Nachschubpunkt des Gegners, sonst null
## (dann gilt die gegnerische Basis).
static func nearest_point(own_base: Vector3, enemy_points: Array[Vector3]) -> Variant:
	var best: Variant = null
	var best_distance := INF
	for point in enemy_points:
		var distance := own_base.distance_squared_to(point)
		if distance < best_distance:
			best_distance = distance
			best = point
	return best


## Erste feindliche Position nahe einem eigenen Gebäude (oder null).
static func threat_near_base(enemy_positions: Array[Vector3], base_positions: Array[Vector3],
		radius: float = BASE_THREAT_RADIUS) -> Variant:
	for enemy in enemy_positions:
		for base in base_positions:
			if Vector2(enemy.x - base.x, enemy.z - base.z).length() <= radius:
				return enemy
	return null
