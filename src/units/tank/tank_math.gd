class_name TankMath
extends RefCounted
## Kettenfahrwerk und Turm (reine Logik, testbar).
##
## Der Panzer fährt nicht seitwärts: Er dreht die Wanne zur Wunschrichtung und fährt erst los,
## wenn er ungefähr ausgerichtet ist. Liegt das Ziel weit hinter ihm, setzt er zurück.

## Ab dieser Abweichung wird rückwärts gefahren statt gewendet.
const REVERSE_ANGLE := deg_to_rad(125.0)
## Ab dieser Restabweichung dreht der Panzer auf der Stelle.
const PIVOT_ANGLE := deg_to_rad(40.0)
## Rückwärts fährt er langsamer.
const REVERSE_SPEED_FACTOR := 0.5


## Neue Wannen-Gierung (x) und vorzeichenbehaftete Geschwindigkeit (y, negativ = rückwärts).
static func drive(current_yaw: float, move_direction: Vector3, max_speed: float, turn_speed_rad: float,
		delta: float) -> Vector2:
	var flat := Vector2(move_direction.x, move_direction.z)
	var amount := minf(flat.length(), 1.0)
	if amount < 0.05:
		return Vector2(current_yaw, 0.0)
	var desired := atan2(-move_direction.x, -move_direction.z)
	var reverse := absf(angle_difference(current_yaw, desired)) > REVERSE_ANGLE
	if reverse:
		desired = wrapf(desired + PI, -PI, PI)
	var new_yaw := rotate_toward(current_yaw, desired, turn_speed_rad * delta)
	var remaining := absf(angle_difference(new_yaw, desired))
	var factor := 0.0 if remaining > PIVOT_ANGLE else cos(remaining)
	var speed := max_speed * amount * factor
	if reverse:
		speed *= -REVERSE_SPEED_FACTOR
	return Vector2(new_yaw, speed)


## Neue Turmdrehung relativ zur Wanne, um in Weltrichtung `world_yaw` zu zielen.
static func turret_step(turret_local_yaw: float, hull_yaw: float, world_yaw: float, turn_speed_rad: float,
		delta: float) -> float:
	var desired_local := angle_difference(hull_yaw, world_yaw)
	return rotate_toward(turret_local_yaw, desired_local, turn_speed_rad * delta)
