class_name Ballistics
extends RefCounted
## Testbare Geschossbahn für Projektilwaffen (Flugzeit, Geschossabfall, Vorhalt).
## Rechnet ohne Luftwiderstand: konstante Horizontalgeschwindigkeit, Schwerkraft nach unten.

const GRAVITY := 9.8


## Position eines Geschosses nach `time` Sekunden.
static func position_at(origin: Vector3, velocity: Vector3, gravity: float, time: float) -> Vector3:
	return origin + velocity * time + Vector3.DOWN * (0.5 * gravity * time * time)


## Geschwindigkeit eines Geschosses nach `time` Sekunden.
static func velocity_at(velocity: Vector3, gravity: float, time: float) -> Vector3:
	return velocity + Vector3.DOWN * (gravity * time)


## Flugzeit bis `distance` Meter (0 bei Hitscan, also speed <= 0).
static func time_to(distance: float, speed: float) -> float:
	if speed <= 0.0:
		return 0.0
	return distance / speed


## Geschossabfall in Metern auf `distance` Meter Entfernung.
static func drop_at(distance: float, speed: float, gravity: float) -> float:
	var time := time_to(distance, speed)
	return 0.5 * gravity * time * time


## Zielpunkt mit Ausgleich für Abfall und Vorhalt auf ein bewegtes Ziel.
static func aim_point(shooter: Vector3, target: Vector3, target_velocity: Vector3, speed: float,
		gravity: float) -> Vector3:
	if speed <= 0.0:
		return target
	var time := time_to(shooter.distance_to(target), speed)
	var lead := target + target_velocity * time
	# Zweiter Schritt: Flugzeit zur vorgehaltenen Position.
	time = time_to(shooter.distance_to(lead), speed)
	return target + target_velocity * time + Vector3.UP * (0.5 * gravity * time * time)
