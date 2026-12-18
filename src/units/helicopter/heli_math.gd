class_name HeliMath
extends RefCounted
## Testbare Flugrechnung für Hubschrauber: Geschwindigkeit, Steigen/Sinken, Höhe halten, Neigung.


## Waagerechte Geschwindigkeit: nähert sich move_direction * speed mit `acceleration` an.
## Unter `min_flight_altitude` (am Boden) bremst der Hubschrauber nur.
static func horizontal_velocity(current: Vector3, move_direction: Vector3, speed: float, acceleration: float,
		altitude: float, delta: float, min_flight_altitude: float = 1.0) -> Vector3:
	var flat := Vector3(move_direction.x, 0.0, move_direction.z).limit_length(1.0)
	var target := flat * speed if altitude >= min_flight_altitude else Vector3.ZERO
	return Vector3(current.x, 0.0, current.z).move_toward(target, acceleration * delta)


## Senkrechte Geschwindigkeit aus vertical_input (-1..1); über max_altitude kein Steigen mehr.
static func vertical_speed(current: float, vertical_input: float, climb_speed: float, altitude: float,
		max_altitude: float, acceleration: float, delta: float) -> float:
	var target := clampf(vertical_input, -1.0, 1.0) * climb_speed
	if altitude >= max_altitude and target > 0.0:
		target = 0.0
	return move_toward(current, target, acceleration * delta)


## Steuereingabe für die KI, um `cruise` Meter über Grund zu halten.
static func hold_altitude_input(altitude: float, cruise: float) -> float:
	return clampf((cruise - altitude) / 4.0, -1.0, 1.0)


## Neigung der Zelle (x = nach vorn, z = zur Seite, Radiant) aus der Geschwindigkeit in lokalen Achsen.
static func tilt(local_velocity: Vector3, max_speed: float, max_tilt: float) -> Vector2:
	if max_speed <= 0.0:
		return Vector2.ZERO
	var forward := clampf(-local_velocity.z / max_speed, -1.0, 1.0)
	var side := clampf(local_velocity.x / max_speed, -1.0, 1.0)
	return Vector2(-forward * max_tilt, -side * max_tilt)
