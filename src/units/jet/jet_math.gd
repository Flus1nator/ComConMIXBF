class_name JetMath
extends RefCounted
## Testbare Flugrechnung für Kampfjets: immer in Bewegung (Mindestgeschwindigkeit), begrenzte Wendigkeit,
## Sicherheitsabstand zum Boden.


## Geschwindigkeit nach Schubhebel (-1 = Mindest-, 0 = Reise-, +1 = Höchstgeschwindigkeit).
static func throttle_speed(current: float, throttle: float, min_speed: float, max_speed: float,
		acceleration: float, delta: float) -> float:
	var cruise := (min_speed + max_speed) * 0.5
	var t := clampf(throttle, -1.0, 1.0)
	var target := lerpf(cruise, max_speed, t) if t >= 0.0 else lerpf(cruise, min_speed, -t)
	return clampf(move_toward(current, target, acceleration * delta), min_speed, max_speed)


## Neigung (Steigwinkel) mit Bodenschutz: zu tief = hochziehen, zu hoch = nicht weiter steigen.
static func safe_pitch(desired: float, altitude: float, min_altitude: float, max_altitude: float,
		max_pitch: float) -> float:
	var pitch := clampf(desired, -max_pitch, max_pitch)
	if altitude < min_altitude:
		pitch = maxf(pitch, minf(0.3, max_pitch))
	elif altitude < min_altitude * 2.0 and pitch < 0.0:
		# Sanft abfangen: je näher am Boden, desto flacher der Sturzflug.
		pitch *= (altitude - min_altitude) / min_altitude
	if altitude > max_altitude:
		pitch = minf(pitch, 0.0)
	return pitch


## Geschwindigkeitsvektor aus Kurs (yaw), Steigwinkel (pitch) und Geschwindigkeit.
static func velocity(yaw: float, pitch: float, speed: float) -> Vector3:
	return Vector3(0.0, sin(pitch), -cos(pitch)).rotated(Vector3.UP, yaw) * speed


## Schräglage (Radiant, nur Darstellung) aus der Drehrate.
static func bank(yaw_rate: float, max_turn_rate: float, max_bank: float) -> float:
	if max_turn_rate <= 0.0:
		return 0.0
	return clampf(yaw_rate / max_turn_rate, -1.0, 1.0) * max_bank


## Kurs zum Kreisen um `center` (Radius `radius`): außerhalb hinfliegen, sonst tangential.
static func orbit_direction(position: Vector3, center: Vector3, radius: float) -> Vector3:
	var to_center := Vector3(center.x - position.x, 0.0, center.z - position.z)
	var distance := to_center.length()
	if distance < 0.001:
		return Vector3.FORWARD
	var inward := to_center / distance
	var tangent := Vector3(-inward.z, 0.0, inward.x)
	var weight := clampf((distance - radius) / radius, 0.0, 1.0)
	return tangent.lerp(inward, weight).normalized()
